/**
 * 「이번 달 계획」 — 지난 달들의 실제 소비 패턴으로 이번 달 예산을 날짜별·항목별로 나눈다.
 * 2026-12-01 사용자: "여태까지 매월 모든 일의 소비 패턴을 분석해서 이번 달 소비 계획을 일별로 아주 디테일하게",
 * "일별로 그냥 이거 이거 계획을 다 세워줬으면" → 기본값은 Claude가 정함(아래 상수).
 *
 * 계산(숫자는 전부 코드, AI 안 씀):
 *  1. 예산: 이번 달 예산(앱 설정). 없으면 최근 3개월 평균의 90%를 '제안 예산'으로.
 *  2. 고정비(월세·관리비 등)는 예상 날짜에 따로 — 이미 나갔으면 그 날, 아니면 지난달 같은 날.
 *  3. 큰 지출 예비비: 한 번에 큰 결제(과거 결제의 상위 5% 금액, 최소 10만원 이상)와 주거비는 하루 계획에 넣지 않고 예비비로.
 *     예비비 = 지난 달들의 큰 지출 월평균(단 (예산 − 고정비)의 10~35% 사이).
 *  4. 나머지 생활비를 날짜별로: 요일 가중치(지난 달들의 요일별 하루 평균) × 시기 가중치(1–10일 / 11–20일 / 21일–말).
 *  5. 하루 항목은 그 요일에 '자주'(그 요일 네 번 중 한 번 이상) 쓴 카테고리만, 금액은 그런 날의 중간값 —
 *     한두 번 있었던 여행·병원 같은 큰돈이 매주 계획에 끼지 않게. 남는 돈은 '그 밖 · 여유'.
 *  6. 매일 다시 나누기: 어제까지 쓴 생활비를 빼고 남은 돈을 오늘~말일에 같은 가중치로 다시 나눈다.
 */

import { kstParts } from './aggregate.js';

export const PLAN_RESERVE_MIN = 0.1;     // 예비비 하한(예산 − 고정비 대비)
export const PLAN_RESERVE_MAX = 0.35;    // 예비비 상한
const HABIT_FREQ = 0.25;                  // 그 요일 네 번 중 한 번 이상 쓴 카테고리만 하루 항목으로
const LUMPY = new Set(['주거/공과금']);      // 하루 계획에 안 넣는 카테고리(월세처럼 한 번에 나가는 것)
export const PLAN_SUGGEST_RATIO = 0.9;   // 예산이 없을 때 최근 3개월 평균의 몇 %를 제안할지
const HISTORY_MONTHS = 6;                 // 패턴을 볼 지난 달 수(끝난 달만)
const MAX_ITEMS = 5;                      // 하루 항목 수(나머지는 '그 밖')

const dayOfWeek = (ymd) => new Date(`${ymd}T00:00:00Z`).getUTCDay();
const part = (ymd) => { const d = Number(ymd.slice(8)); return d <= 10 ? 0 : d <= 20 ? 1 : 2; };
const round100 = (v) => Math.round(v / 100) * 100;
/**
 * total을 가중치대로 100원 단위로 나누되 합이 total과 정확히 같게 — 정해 둔 예산에 딱 맞게.
 * 반올림 대신 내림 + 남은 100원 단위를 소수점이 큰 칸부터 하나씩(최대 나머지 방식), 100원 미만은 가장 큰 칸에.
 * 그래서 어떤 칸도 음수가 되지 않는다(반올림만 하면 남은 돈이 적을 때 −50원 같은 날이 생겼음).
 */
export function splitExact(total, weights) {
  const sum = weights.reduce((s, w) => s + w, 0);
  if (!(total > 0) || !(sum > 0)) return weights.map(() => 0);
  const units = Math.floor(total / 100);
  const exact = weights.map((w) => (units * w) / sum);
  const parts = exact.map(Math.floor);
  let left = units - parts.reduce((s, v) => s + v, 0);
  const order = exact.map((v, i) => [v - Math.floor(v), i]).sort((a, b) => b[0] - a[0] || a[1] - b[1]);
  for (let k = 0; left > 0; k = (k + 1) % order.length, left--) parts[order[k][1]] += 1;
  const cents = parts.map((u) => u * 100);
  cents[cents.indexOf(Math.max(...cents))] += total - units * 100;
  return cents;
}
const cleanName = (s) => String(s ?? '').replace(/\s+/g, ' ').trim().slice(0, 14);

/** 고정비로 잡힌 결제인지(그 달 고정비 목록의 날짜·금액·가게와 같은지) */
function fixedKeySet(summary) {
  return new Set((summary.fixedExpenses || []).filter((f) => f.status === 'paid' && f.date)
    .map((f) => `${f.date}|${f.amount}|${f.merchant ?? ''}`));
}
const isFixedTx = (keys, t) => keys.has(`${t.date}|${t.amount}|${t.merchant}`);

/**
 * @param {object} p
 * @param {object} p.current 이번 달 요약(buildSummary 결과)
 * @param {Array<{month:string, summary:object}>} p.history 끝난 지난 달들 요약(오래된 → 최근)
 * @param {Date} p.now
 */
export function buildPlan({ current, history = [], now = new Date() }) {
  const today = kstParts(now).ymd;
  const month = current.periodStart.slice(0, 7);
  const daysInMonth = current.daysInMonth;
  const hist = history.slice(-HISTORY_MONTHS);
  if (!hist.length) return null;

  // ── 지난 달들의 패턴 ──
  // 큰 결제 기준: 고정비·주거비를 뺀 결제의 상위 5% 금액(최소 10만원)
  const singles = [];
  for (const { summary } of hist) {
    const keys = fixedKeySet(summary);
    for (const t of summary.transactions || []) if (t.amount > 0 && t.kind !== 'returned' && !isFixedTx(keys, t) && !LUMPY.has(t.category)) singles.push(t.amount);
  }
  singles.sort((a, b) => a - b);
  const bigThreshold = Math.max(100000, Math.round((singles[Math.floor(singles.length * 0.95)] ?? 100000) / 10000) * 10000);
  // 큰 결제의 환불(음수)도 큰 지출 쪽으로 — 생활비에 더해지면 남은 날 계획이 부풀고 예비비는 계속 '쓴 것'으로 남는다
  const isBig = (t) => Math.abs(t.amount) >= bigThreshold || LUMPY.has(t.category);

  const lifeByDate = new Map();
  const dayCat = new Map(); // 날짜 → 카테고리 → {amount, count, merchants}
  const dowDays = Array(7).fill(0);
  let bigTotal = 0;
  for (const { summary } of hist) {
    const keys = fixedKeySet(summary);
    for (const d of summary.byDay || []) { lifeByDate.set(d.date, 0); dowDays[dayOfWeek(d.date)]++; }
    for (const t of summary.transactions || []) {
      if (t.kind === 'returned' || isFixedTx(keys, t)) continue;
      if (isBig(t)) { bigTotal += t.amount; continue; } // 환불은 빼서(순액)
      lifeByDate.set(t.date, (lifeByDate.get(t.date) ?? 0) + t.amount);
      if (t.amount <= 0) continue;
      const cats = dayCat.get(t.date) ?? new Map();
      const c = cats.get(t.category) ?? { amount: 0, count: 0, merchants: [] };
      c.amount += t.amount; c.count += 1;
      const name = cleanName(t.merchant);
      if (name && !/\*/.test(name)) c.merchants.push(name);
      cats.set(t.category, c);
      dayCat.set(t.date, cats);
    }
  }
  // 요일별 습관: 그 요일에 그 카테고리를 쓴 날의 비율·그런 날의 중간 금액·중간 횟수·자주 간 가게
  const median = (xs) => { const v = [...xs].sort((a, b) => a - b); return v.length ? v[Math.floor((v.length - 1) / 2)] : 0; };
  const habits = Array.from({ length: 7 }, (_, w) => {
    const per = new Map();
    for (const [date, cats] of dayCat) {
      if (dayOfWeek(date) !== w) continue;
      for (const [name, c] of cats) {
        const h = per.get(name) ?? { days: 0, amounts: [], counts: [], merchants: new Map() };
        h.days += 1; h.amounts.push(c.amount); h.counts.push(c.count);
        for (const m of c.merchants) h.merchants.set(m, (h.merchants.get(m) ?? 0) + 1);
        per.set(name, h);
      }
    }
    return [...per].map(([category, h]) => ({
      category, freq: h.days / Math.max(1, dowDays[w]), amount: median(h.amounts), times: median(h.counts),
      hint: [...h.merchants].sort((a, b) => b[1] - a[1]).slice(0, 2).map(([m]) => m).join(' · '),
    })).filter((h) => h.freq >= HABIT_FREQ).sort((a, b) => b.freq * b.amount - a.freq * a.amount).slice(0, MAX_ITEMS);
  });
  const dates = [...lifeByDate.keys()];
  const overall = dates.reduce((s, d) => s + lifeByDate.get(d), 0) / Math.max(1, dates.length);
  const avgOf = (filter) => {
    const ds = dates.filter(filter);
    return ds.length ? ds.reduce((s, d) => s + lifeByDate.get(d), 0) / ds.length : overall;
  };
  const dowWeight = Array.from({ length: 7 }, (_, w) => (overall > 0 ? avgOf((d) => dayOfWeek(d) === w) / overall : 1));
  const partWeight = [0, 1, 2].map((p) => (overall > 0 ? avgOf((d) => part(d) === p) / overall : 1));
  const weight = (ymd) => Math.max(0.2, dowWeight[dayOfWeek(ymd)] * partWeight[part(ymd)]);
  const bigMonthly = bigTotal / hist.length;

  // ── 예산·고정비·예비비 ──
  const recent = hist.slice(-3).map((h) => h.summary.total);
  const suggested = Math.round((recent.reduce((s, v) => s + v, 0) / recent.length) * PLAN_SUGGEST_RATIO / 10000) * 10000;
  const budget = current.budget > 0 ? current.budget : suggested;
  const fixedTotal = current.fixedExpensesTotal ?? 0;
  const spendable = Math.max(0, budget - fixedTotal);
  const reserve = round100(Math.min(spendable * PLAN_RESERVE_MAX, Math.max(spendable * PLAN_RESERVE_MIN, bigMonthly)));
  const life = Math.max(0, budget - fixedTotal - reserve);

  // 고정비 날짜: 나갔으면 그날, 아니면 지난 달들에서 그 항목이 나간 날(최근 것)
  const lastDay = (name) => {
    for (let i = hist.length - 1; i >= 0; i--) {
      const f = (hist[i].summary.fixedExpenses || []).find((x) => x.name === name && x.status === 'paid' && x.date);
      if (f) return Math.min(Number(f.date.slice(8)), daysInMonth);
    }
    return null;
  };
  const fixedByDate = new Map();
  const fixedUndated = [];
  const todayDay = today.startsWith(month) ? Number(today.slice(8)) : 0;
  for (const f of current.fixedExpenses || []) {
    const paid = f.status === 'paid';
    let day = paid && f.date ? Number(f.date.slice(8)) : lastDay(f.name);
    const item = { name: f.name, amount: f.amount ?? 0, paid };
    if (!day) { fixedUndated.push(item); continue; }
    // 예정일이 지났는데 아직 안 나간 고정비는 지난 날 카드에 묻히지 않게 오늘 카드로(원래 예정일은 dueDay)
    if (!paid && todayDay && day < todayDay) { item.overdue = true; item.dueDay = day; day = todayDay; }
    const ymd = `${month}-${String(day).padStart(2, '0')}`;
    fixedByDate.set(ymd, [...(fixedByDate.get(ymd) ?? []), item]);
  }

  // ── 이번 달 실제(고정비·큰 지출 따로) ──
  const curKeys = fixedKeySet(current);
  const actualLife = new Map();
  const bigByDate = new Map();
  let bigUsed = 0;
  for (const t of current.transactions || []) {
    if (isFixedTx(curKeys, t)) continue;
    if (t.kind !== 'returned' && isBig(t)) {
      bigUsed += t.amount;
      bigByDate.set(t.date, [...(bigByDate.get(t.date) ?? []), { merchant: cleanName(t.merchant), amount: t.amount }]);
      continue;
    }
    actualLife.set(t.date, (actualLife.get(t.date) ?? 0) + t.amount);
  }

  // ── 날짜별 계획: 처음 계획(1일 기준) + 다시 나눈 계획(오늘부터) ──
  const all = Array.from({ length: daysInMonth }, (_, i) => `${month}-${String(i + 1).padStart(2, '0')}`);
  const wSum = all.reduce((s, d) => s + weight(d), 0);
  const spentBefore = all.filter((d) => d < today).reduce((s, d) => s + (actualLife.get(d) ?? 0), 0);
  const reserveOver = Math.max(0, bigUsed - reserve); // 예비비를 넘긴 큰 지출은 남은 생활비에서
  const remaining = Math.max(0, life - spentBefore - reserveOver);
  const restDays = all.filter((d) => d >= today);
  const restW = restDays.reduce((s, d) => s + weight(d), 0);

  // 하루 항목: 그 요일의 습관 카테고리를 보통 금액대로 놓고, 계획 금액에 맞게 줄이거나(넘으면) 남는 돈은 '그 밖 · 여유'
  const itemsFor = (ymd, amount) => {
    if (amount <= 0) return [];
    const hs = habits[dayOfWeek(ymd)];
    const want = hs.reduce((s, h) => s + h.amount, 0);
    const scale = want > amount ? amount / want : 1;
    const items = hs.map((h) => ({ category: h.category, amount: round100(h.amount * scale), hint: h.hint, times: h.times }))
      .filter((i) => i.amount >= 500);
    const rest = amount - items.reduce((s, i) => s + i.amount, 0);
    if (rest >= 500 || (rest > 0 && !items.length)) items.push({ category: '그 밖 · 여유', amount: rest, hint: '', times: 0 });
    else if (rest !== 0 && items.length) items[0].amount += rest; // 몇백 원 차이는 첫 항목에 — 항목 합 = 그날 계획
    return items;
  };

  // 날짜별 금액: 처음 계획은 생활비 전체를, 지금 계획은 남은 생활비를 오늘~말일에 — 둘 다 합이 정확히 맞게
  const baseParts = splitExact(life, all.map(weight));
  const restParts = splitExact(remaining, restDays.map(weight));
  const days = all.map((ymd, i) => {
    const base = baseParts[i];
    const planned = ymd >= today ? restParts[restDays.indexOf(ymd)] : base;
    const actual = ymd <= today ? (actualLife.get(ymd) ?? 0) : null;
    const state = ymd > today ? 'future' : ymd === today ? 'today' : (actual <= base ? 'under' : 'over');
    return {
      date: ymd, weekday: dayOfWeek(ymd), base, planned, actual, state,
      items: itemsFor(ymd, planned),
      fixed: fixedByDate.get(ymd) ?? [],
      big: bigByDate.get(ymd) ?? [],
    };
  });

  // 정해 둔 예산으로 계획이 안 되는 경우는 숨기지 않고 알린다(2026-12-01 사용자: "정해진 예산에 맞춰서 계획을 짜줘야 해")
  const warnings = [];
  if (budget < fixedTotal) warnings.push(`예산이 고정비(${fixedTotal.toLocaleString('en-US')}원)보다 작아요 — 하루하루 쓸 돈이 없어요`);
  else if (life === 0) warnings.push('고정비와 예비비를 빼면 하루하루 쓸 돈이 남지 않아요');
  else if (remaining === 0 && restDays.length) warnings.push('이번 달 생활비를 다 썼어요 — 남은 날은 0원 계획이에요');
  if (bigUsed > reserve) warnings.push(`큰 지출이 예비비보다 ${(bigUsed - reserve).toLocaleString('en-US')}원 많아서 남은 날 생활비에서 줄였어요`);

  return {
    month, budget, budgetSuggested: !(current.budget > 0), fixedTotal, reserve, reserveUsed: bigUsed, life,
    spentLife: spentBefore + (actualLife.get(today) ?? 0), remaining, bigThreshold,
    fixedUndated, days, warnings,
    // 하루 생활비 — 계획(생활비 ÷ 이달 날수) · 평소(지난 달들 하루 평균) · 남은 날 하루(남은 생활비 ÷ 남은 날)
    daily: { plan: Math.round(life / daysInMonth), usual: Math.round(overall),
      left: restDays.length ? Math.round(remaining / restDays.length) : 0, months: hist.length },
    basis: { months: hist.map((h) => h.month), dayAverage: Math.round(overall),
      weekdayWeights: dowWeight.map((w) => Math.round(w * 100) / 100), partWeights: partWeight.map((w) => Math.round(w * 100) / 100) },
  };
}

// ── 결제 직후 알림 문구 ──
// 2026-12-01 사용자(고도화 2번): 결제 문자가 들어오면 단축어가 서버 응답의 `notice`를 「알림 보기」로 띄운다 —
// "쿠팡 12,000원 · 오늘 3,800원 남음 · 이번 달 생활비 62.3만 남음". 계획(plan)이 없으면 예산·합계로.
const noticeWon = (v) => `${Math.abs(Math.round(v)).toLocaleString('en-US')}원`;
/** 앱의 Won.compact와 같은 모양: 1만 이상은 "62.3만", 아래는 "3,800원" */
const noticeShort = (v) => {
  const a = Math.abs(Math.round(v));
  const s = a >= 10000 ? `${String(Math.round(a / 1000) / 10).replace(/\.0$/, '')}만` : `${a.toLocaleString('en-US')}원`;
  return v < 0 ? `-${s}` : s;
};

/**
 * 결제 한 건이 반영된 뒤의 요약으로 알림 한 줄을 만든다.
 * @param {object} summary 그 결제를 넣고 다시 계산한 이번 달 요약(summarizeLedger 결과, plan 포함)
 * @param {object} rec 방금 들어온 결제(문자 레코드)
 */
export function paymentNotice(summary, rec, now = new Date()) {
  const name = cleanName(rec.merchant) || '결제';
  const head = `${name} ${rec.amount < 0 ? '취소 ' : ''}${noticeWon(rec.amount)}`;
  const fixed = (summary.fixedExpenses || []).find((f) => f.status === 'paid' && f.date === rec.date && f.amount === rec.amount);
  if (fixed) return `${head} · 고정비(${fixed.name})`;
  const p = summary.plan;
  const today = kstParts(now).ymd;
  const t = p?.days?.find((d) => d.date === today);
  if (!p || !t) {
    return summary.budget > 0
      ? `${head} · 이번 달 예산 ${noticeShort(summary.budgetRemaining ?? summary.budget - summary.total)} 남음`
      : `${head} · 이번 달 ${noticeShort(summary.total)}`;
  }
  if (Math.abs(rec.amount) >= (p.bigThreshold ?? Infinity)) {
    const left = p.reserve - (p.reserveUsed ?? 0);
    return left >= 0
      ? `${head} · 큰 지출 → 예비비 ${noticeShort(left)} 남음`
      : `${head} · 큰 지출이 예비비보다 ${noticeShort(-left)} 많아서 남은 날 생활비에서 줄여요`;
  }
  const spentToday = t.actual ?? 0;
  const todayLeft = t.planned - spentToday;
  const monthLeft = (p.remaining ?? 0) - spentToday;           // 오늘 쓴 것까지 뺀 이번 달 남은 생활비
  const restDays = p.days.filter((d) => d.date > today).length;
  const todayPart = todayLeft >= 0 ? `오늘 ${noticeShort(todayLeft)} 남음` : `오늘 계획보다 ${noticeShort(-todayLeft)} 넘음`;
  let monthPart;
  if (monthLeft < 0) monthPart = `이번 달 생활비 ${noticeShort(-monthLeft)} 넘음`;
  else if (todayLeft < 0 && restDays) monthPart = `내일부터 하루 ${noticeShort(monthLeft / restDays)}`;
  else monthPart = `이번 달 생활비 ${noticeShort(monthLeft)} 남음`;
  return `${head} · ${todayPart} · ${monthPart}`;
}

/** 입금 문자 알림 — 친구가 보낸 돈이면 앱에서 체크해야 지출에서 빠진다 */
export function depositNotice(rec) {
  return `입금 ${noticeWon(rec.amount)}${rec.merchant ? ` (${cleanName(rec.merchant)})` : ''} · 돌려받은 돈이면 앱 「받은 돈」에서 체크`;
}
