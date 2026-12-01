/**
 * 뱅크샐러드 원장 + 문자 원장 → 요약에 쓸 레코드 목록.
 *
 * 뱅크샐러드로 불러온 기간 안에서는 뱅크샐러드가 정답이다. 그 기간의 문자 건은
 * 같은 금액·날짜(±1일)의 뱅크샐러드 건과 짝지어 버린다(두 번 세지 않기).
 * 짝이 없는 문자 건은 그 기간을 내보낸 시각 24시간 전 이후면 뱅크샐러드 동기화 지연으로 보고 남기고,
 * 그보다 오래됐으면 뱅크샐러드가 일부러 뺀 것(페이 충전=이체 등)으로 보고 버린다.
 *
 * "불러온 기간"은 마지막 파일 하나가 아니라 지금까지 불러온 파일들이 덮은 기간 전체다(coverage).
 * 2026-10-02에 10/1–10/2만 담긴 파일을 불러오자, 마지막 파일 기간만 보던 예전 코드는 9월 문자를
 * 9월 뱅크샐러드 기록과 짝짓지 않고 그대로 더해 9월이 두 번 세졌다.
 */

import { buildSummary, budgetFor, monthKey, monthEnd, prevMonthKey } from './aggregate.js';
import { parseSms, isMaskedName } from './sms.js';
import { buildPlan } from './plan.js';

const DAY = 86400000;
const dayNum = (ymd) => Date.parse(`${ymd}T00:00:00Z`) / DAY;
const SYNC_LAG_MS = 24 * 3600000;

const norm = (s) => String(s ?? '').normalize('NFKC').toUpperCase().replace(/[^0-9A-Z가-힣]/g, '');

/**
 * 해외결제 추정액(환율 환산)은 실제 원화 청구액과 딱 맞지 않고, 카드사 매입이 며칠 늦다.
 * 그래서 ±10일 안에서 가게 이름이 겹치거나 금액이 5% 이내면 같은 건으로 보고,
 * 짝이 없으면 뱅크샐러드에 아직 안 올라온 것으로 보고 남긴다.
 */
function matchesEstimated(p, s) {
  if (Math.abs(dayNum(p.r.date) - dayNum(s.date)) > 10) return false;
  const a = norm(p.r.merchant);
  const b = norm(s.merchant);
  const nameHit = a && b && (a.includes(b) || b.includes(a));
  const amountHit = Math.abs(p.r.amount - s.amount) <= Math.abs(s.amount) * 0.05;
  return nameHit || amountHit;
}

const smsMs = (s) => Date.parse(`${s.date}T${s.time || '00:00'}:00+09:00`);

/** 계좌→간편결제 충전. 뱅크샐러드는 이걸 "이체"로 빼고 실제 결제를 따로 보여준다. 국민은행 문자에는 'PAYCO결제'로도 온다. */
const PAY_CHARGE = /(카카오페이|네이버페이|토스|페이코|PAYCO|충전)/i;

const shiftDay = (ymd, n) => new Date(Date.parse(`${ymd}T00:00:00Z`) + n * DAY).toISOString().slice(0, 10);

/**
 * 뱅크샐러드로 불러온 기간들 [{start, end, exportedAt}] — 불러오기마다 ledger.coverage에 쌓인다(addCoverage).
 * coverage가 없던 예전 원장은 마지막 파일 기간 + 그 앞(처음 불러온 날 ~ 그 앞의 마지막 기록일)으로 짐작한다.
 * 그 앞 구간은 언제 내보냈는지 모르니 마지막 기록일이 끝나는 시각(23:59:59)을 내보낸 시각으로 본다.
 */
export function coverageOf(ledger) {
  if (Array.isArray(ledger.coverage)) return ledger.coverage;
  const last = ledger.lastRange;
  if (!last) return [];
  const out = [];
  const start = ledger.coverageStart;
  if (start && start < last.start) {
    const end = (ledger.records || []).reduce((m, r) => (r.date >= start && r.date < last.start && (!m || r.date > m) ? r.date : m), null);
    if (end) out.push({ start, end, exportedAt: `${end}T23:59:59+09:00` });
  }
  out.push({ start: last.start, end: last.end, exportedAt: ledger.exportedAt || null });
  return out;
}

/** 새로 불러온 파일 기간을 덮어씌운다 — 그 기간은 새 파일이 정답. keepFrom보다 오래된 구간은 정리. */
export function addCoverage(coverage, range, exportedAt, keepFrom = null) {
  const out = [];
  for (const c of coverage) {
    if (c.end < range.start || c.start > range.end) { out.push(c); continue; }
    if (c.start < range.start) out.push({ ...c, end: shiftDay(range.start, -1) });
    if (c.end > range.end) out.push({ ...c, start: shiftDay(range.end, 1) });
  }
  out.push({ start: range.start, end: range.end, exportedAt });
  return out.filter((c) => !keepFrom || c.end >= keepFrom).sort((a, b) => a.start.localeCompare(b.start));
}

/** range+exportedAt(파일 하나) 또는 coverage(여러 기간) → 기간 목록. 없으면 null(문자만으로 계산). */
function toCoverage({ coverage, range, exportedAt }) {
  if (coverage && coverage.length) return coverage;
  return range ? [{ ...range, exportedAt }] : null;
}
const coveringOf = (cov, date) => cov.find((c) => c.start <= date && date <= c.end);

/**
 * 같은 결제가 카드 문자와 은행 문자로 둘 다 온 경우(체크카드 등): 금액이 같고
 * 5분 안이면 은행 쪽을 버린다.
 */
export function dedupeCardBankSms(sms) {
  const cards = sms.filter((s) => s.kind === 'card');
  return sms.filter((s) => s.kind !== 'bank'
    || !cards.some((c) => c.amount === s.amount && c.date === s.date && Math.abs(smsMs(c) - smsMs(s)) <= 5 * 60000));
}

/**
 * 지출이 아닌 계좌 출금(뱅크샐러드의 출금 이체, 카드대금 안내 문자)과 같은 돈인 계좌 출금 문자를 거른다.
 * 이체는 금액 같고 날짜 ±1일, 카드대금은 안내 문자 날짜 기준 앞뒤 31일 안(KB는 결제일 전에 미리 빠져나가기도 한다).
 * 각 항목은 문자 한 건에만 쓴다. 카드 문자·해외 추정액은 건드리지 않는다.
 */
function dropNonSpending(sms, transfersOut = [], cardBills = []) {
  const pool = [
    ...transfersOut.map((t) => ({ t, days: 1, used: false })),
    ...cardBills.map((t) => ({ t, days: 31, used: false })),
  ];
  if (!pool.length) return sms;
  return sms.filter((s) => {
    if (s.kind !== 'bank' || s.estimated || !(s.amount > 0)) return true;
    const hit = pool.find((p) => !p.used && p.t.amount === s.amount && Math.abs(dayNum(p.t.date) - dayNum(s.date)) <= p.days);
    if (!hit) return true;
    hit.used = true;
    return false;
  });
}

export function mergeLedger({ banksalad = [], sms: rawSms = [], range = null, exportedAt = null, coverage = null, transfersOut = [], cardBills = [] }) {
  const sms = dropNonSpending(dedupeCardBankSms(rawSms), transfersOut, cardBills);
  const cov = toCoverage({ coverage, range, exportedAt });
  if (!cov) return [...banksalad, ...sms];
  const pool = banksalad.map((r) => ({ r, used: false }));
  const kept = [];
  for (const s of sms) {
    if (s.estimated) {
      const hit = pool.find((p) => !p.used && matchesEstimated(p, s));
      if (hit) hit.used = true; else kept.push(s);
      continue;
    }
    const c = coveringOf(cov, s.date);
    if (!c) { kept.push(s); continue; } // 아직 뱅크샐러드로 불러온 적 없는 날
    const exportedMs = c.exportedAt ? Date.parse(c.exportedAt) : null;
    const match = pool.find((p) => !p.used && p.r.amount === s.amount && Math.abs(dayNum(p.r.date) - dayNum(s.date)) <= 1);
    if (match) { match.used = true; continue; }
    const t = smsMs(s);
    // 내보내기 전에 있었던 충전은 뱅크샐러드가 이미 이체로 처리하고 실제 결제를 따로 보여준다 → 버림
    if (s.kind === 'bank' && PAY_CHARGE.test(s.merchant) && exportedMs != null && t <= exportedMs) continue;
    if (exportedMs == null || t >= exportedMs - SYNC_LAG_MS) kept.push(s);
  }
  return [...banksalad, ...kept];
}

/**
 * 들어온 돈(「받은 돈」 목록)도 지출과 같은 규칙으로 합친다: 내보내기 기간 안은 뱅크샐러드가 정답이고,
 * 문자 입금은 금액·날짜(±1일)가 같은 뱅크샐러드 입금이 있으면 버린다. 짝 없는 문자 입금은
 * 기간 밖이거나 내보낸 시각 24시간 전 이후면 남긴다(뱅크샐러드 동기화 지연).
 */
export function mergeDeposits({ banksalad = [], sms = [], range = null, exportedAt = null, coverage = null }) {
  const cov = toCoverage({ coverage, range, exportedAt });
  if (!cov) return [...banksalad, ...sms];
  const pool = banksalad.map((r) => ({ r, used: false }));
  const kept = [];
  for (const s of sms) {
    const c = coveringOf(cov, s.date);
    if (!c) { kept.push(s); continue; }
    const exportedMs = c.exportedAt ? Date.parse(c.exportedAt) : null;
    const match = pool.find((p) => !p.used && p.r.amount === s.amount && Math.abs(dayNum(p.r.date) - dayNum(s.date)) <= 1);
    if (match) { match.used = true; continue; }
    if (exportedMs == null || smsMs(s) >= exportedMs - SYNC_LAG_MS) kept.push(s);
  }
  return [...banksalad, ...kept];
}

/** 원장을 몇 달치 보관하는지 — 월별 지출(최근 12개월 + 이번 달)용. ledger-adapter·marks.js와 같은 값 */
export const LEDGER_KEEP_DAYS = 400;

/**
 * 요약에 올릴 수 있는 달(오래된 것 → 이번 달). 뱅크샐러드로 처음 불러온 날(ledger.coverageStart)과 보관 기간
 * 중 늦은 날부터인데, 그날이 1일이 아니면 그 달은 일부만 있어서 합계가 작게 나오므로 빼고 다음 달부터.
 */
export function coveredMonths(ledger, now = new Date()) {
  const cur = monthKey(now);
  const keepFrom = new Date(now.getTime() - LEDGER_KEEP_DAYS * DAY).toISOString().slice(0, 10);
  const firstRecord = (ledger.records || []).reduce((min, r) => (!min || r.date < min ? r.date : min), null);
  const known = ledger.coverageStart || (ledger.lastRange && ledger.lastRange.start) || firstRecord || `${cur}-01`;
  const start = known > keepFrom ? known : keepFrom;
  let month = start.slice(0, 7);
  if (start.slice(8, 10) !== '01') month = nextMonthKey(month);
  const out = [];
  while (month <= cur && out.length < 24) { out.push(month); month = nextMonthKey(month); }
  return out.length ? out : [cur];
}

function nextMonthKey(month) {
  const [y, m] = month.split('-').map(Number);
  return m === 12 ? `${y + 1}-01` : `${y}-${String(m + 1).padStart(2, '0')}`;
}

/**
 * 원장(staticData.ledger) → 앱이 받는 요약. 스케줄 실행과 문자 도착 둘 다 이걸 쓴다.
 * month("2026-07")를 주면 그 달 전체 요약(pastMonth: true) — 그 달이 끝난 시점으로 계산한다.
 * 요약엔 월별 합계(monthlyTotals)와 보는 달의 지난달 날짜별 금액(lastMonthByDay, 그래프 비교선)이 같이 붙는다.
 */
/**
 * 데이터 점검(2026-11-26 사용자 "자잘한 오류·정합성 불일치 위험 검토" → 조용히 틀어지는 것을 알아채게).
 * - lostSms: 문자 수집함에선 규칙으로 읽혔는데 기록에 없는 문자 — 불러오기·표시 저장과 동시에 돌아 서로 덮어쓴 경우
 * - oddMerchants: 최근 35일 문자 중 가게 이름이 카드 주인 이름("김*섭")·"가맹점 미상"인 것 — 카드사 문자 양식이 또 바뀐 신호
 * 앱이 메인 화면에 한 줄로 띄운다(Summary.health). 수집함(sd.smsInbox)이 있을 때만.
 */
export function checkHealth(ledger, inbox = [], now = new Date()) {
  const keepFrom = new Date(now.getTime() - 70 * DAY).toISOString().slice(0, 10);
  const recentFrom = new Date(now.getTime() - 35 * DAY).toISOString().slice(0, 10);
  const lostSms = [];
  for (const m of inbox) {
    if (!m || typeof m.text !== 'string' || !/^(parsed|deposit)$/.test(String(m.result))) continue;
    const r = parseSms(m.text.replace('[테스트]', ''), { receivedAt: new Date(m.receivedAt) });
    if (!r.record || r.record.date < keepFrom || r.record.estimated) continue;
    const pool = r.kind === 'deposit' ? (ledger.smsDeposits || []) : (ledger.smsRecords || []);
    if (!pool.some((s) => s.date === r.record.date && s.time === r.record.time && s.amount === r.record.amount)) {
      lostSms.push({ date: r.record.date, time: r.record.time, amount: r.record.amount });
    }
  }
  const oddMerchants = (ledger.smsRecords || []).filter((s) => s.date >= recentFrom && s.kind === 'card'
    && (isMaskedName(s.merchant) || s.merchant === '가맹점 미상')).length;
  const issues = [];
  if (lostSms.length) issues.push(`기록에 없는 결제 문자 ${lostSms.length}건`);
  if (oddMerchants) issues.push(`가게 이름을 못 읽은 문자 ${oddMerchants}건`);
  return { lostSms, oddMerchants, issues };
}

export function summarizeLedger(ledger, { budget = 0, now = new Date(), month = null, inbox = null } = {}) {
  const sms = ledger.smsRecords || [];
  const coverage = coverageOf(ledger);
  const merged = mergeLedger({ banksalad: ledger.records || [], sms, coverage, transfersOut: ledger.transfersOut || [], cardBills: ledger.cardBills || [] });
  const deposits = mergeDeposits({ banksalad: ledger.deposits || [], sms: ledger.smsDeposits || [], coverage });
  const cur = monthKey(now);
  const months = coveredMonths(ledger, now);
  const past = month && month !== cur;
  const base = { deposits, returnedMarks: ledger.returnedMarks || [], fixedRules: ledger.fixedRules || [], excludedMarks: ledger.excludedMarks || [], categoryRules: ledger.categoryRules || [] };
  const cache = new Map();
  const monthSummary = (m) => {
    if (!cache.has(m)) {
      const at = m === cur ? now : monthEnd(m);
      const b = m === cur ? budget : budgetFor(ledger.budgetConfig ?? {}, at);
      cache.set(m, buildSummary(merged, { ...base, budget: b, now: at }));
    }
    return cache.get(m);
  };
  const shown = past ? month : cur;
  const summary = { ...monthSummary(shown) };
  summary.monthlyTotals = months.map((m) => ({ month: m, total: monthSummary(m).total, ...(m === cur ? { partial: true } : {}) }));
  const prev = prevMonthKey(shown);
  summary.lastMonthByDay = months.includes(prev) ? monthSummary(prev).byDay : [];
  if (past) summary.pastMonth = true;
  // 「이번 달 계획」 — 이번 달 요약에만. 계획 계산이 실패해도 요약은 그대로 나가게
  if (!past) {
    try {
      const history = months.filter((m) => m !== cur).map((m) => ({ month: m, summary: monthSummary(m) }));
      summary.plan = buildPlan({ current: summary, history, now });
    } catch (e) {
      summary.plan = null;
    }
  }
  const smsUsed = merged.filter((r) => r.origin === 'sms').length;
  const ageDays = ledger.exportedAt ? (now.getTime() - Date.parse(ledger.exportedAt)) / DAY : Infinity;
  summary.dataSource = 'banksalad+sms';
  summary.exportedAt = ledger.exportedAt || null;
  summary.sourceStatus = [
    { name: '뱅크샐러드', status: ledger.exportedAt ? 'ok' : 'missing', rows: (ledger.records || []).length, range: ledger.lastRange || null, exportedAt: ledger.exportedAt || null },
    { name: '문자', status: 'ok', rows: smsUsed, received: sms.length },
  ];
  summary.hasSourceError = false;
  summary.stale = ageDays > 7; // 문자가 매일 채워주므로, 뱅크샐러드 내보내기가 일주일 넘게 없을 때만 ⚠
  if (inbox) summary.health = checkHealth(ledger, inbox, now);
  return summary;
}
