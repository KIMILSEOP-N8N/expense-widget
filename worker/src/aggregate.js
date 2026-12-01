/**
 * 지출 레코드 → 위젯이 그대로 그릴 수 있는 요약 객체.
 *
 * 기준: 매월 1일 00:00 (KST) ~ 현재 시각.
 * 한국 표준시는 서머타임이 없어서 UTC+9 고정으로 계산해도 안전합니다.
 */

import { categorize, exactCategory, FIXED_EXPENSES, CATEGORY_OPTIONS } from './categories.js';

const KST_OFFSET_MS = 9 * 60 * 60 * 1000;

/**
 * 위젯(홈화면 숫자)에서 뺄 카테고리.
 * 월세·관리비 같은 고정 지출은 "매일 얼마 썼나"를 보려는 위젯의 목적과 안 맞는다는
 * 사용자 요청(2026-08-27)으로 도입. 대시보드의 total/byCategory 는 그대로 전체를 보여준다
 * — widgetTotal 만 이 목록만큼 뺀 값이다.
 */
export const WIDGET_EXCLUDE_CATEGORIES = ['주거/공과금'];

/**
 * 「받은 돈」에서 사용자가 체크한 입금(친구가 돌려준 돈 등)이 들어가는 카테고리.
 * 원래 결제의 카테고리에서 빼지 않고 이 줄로 따로 뺀다(2026-09-27 사용자 결정).
 */
export const RETURNED_CATEGORY = '돌려받은 돈';

const DAY_MS = 86400000;
const dayDiff = (a, b) => Math.abs(Date.parse(`${a}T00:00:00Z`) - Date.parse(`${b}T00:00:00Z`)) / DAY_MS;

/** 가게 이름 비교용: 전각·공백·기호 차이를 무시한다 */
export const merchantKey = (s) => String(s ?? '').normalize('NFKC').toUpperCase().replace(/[^0-9A-Z가-힣]/g, '');

/**
 * 「받은 돈」 목록에 아예 올리지 않을 입금(보낸 사람·적요 키워드, merchantKey로 비교) — 「숨긴 입금」에도 안 나온다.
 * 2026-09-27 사용자: "주식회사 페이지원으로 들어온 돈은 월급이라 빼줘", "월급은 아예 내역에서도 안 보이게".
 * (충전·내 계좌끼리 같은 나머지 걸러낸 입금은 banksalad.js·sms.js가 excludeReason을 붙여 숨긴 입금으로 보낸다.)
 */
export const DEPOSIT_EXCLUDES = ['페이지원'];
const isExcludedDeposit = (d) => DEPOSIT_EXCLUDES.some((k) => merchantKey(d.merchant).includes(merchantKey(k)));

/**
 * 월급을 받은 뒤 내 다른 계좌로 옮긴 것(같은 금액의 '내 계좌끼리' 입금, 월급 날~3일 뒤)도 월급과 같이 뺀다.
 * 2026-09-27 사용자: 9/23 월급(우리은행) → 같은 날 국민은행 "김일섭 2,654,970"도 "안 보이게 해줘".
 */
function isMovedSalary(d, salaries) {
  if (d.excludeReason !== '내 계좌끼리') return false;
  return salaries.some((s) => s.amount === d.amount && d.date >= s.date && dayDiff(d.date, s.date) <= 3);
}

/** 앱이 입금 하나를 가리킬 때 쓰는 id */
export const depositId = (d) => `${d.date}|${d.time}|${d.amount}|${d.merchant}`;

/**
 * 체크 표시(marks: {date, amount, merchant}) → 체크된 입금들.
 * 문자로 먼저 들어온 입금을 체크한 뒤 뱅크샐러드 내보내기가 같은 입금을 다른 시각·적요로
 * 바꿔 놓아도 체크가 풀리지 않게, 금액이 같고 날짜가 ±1일이면 같은 입금으로 본다.
 * 한 표시는 입금 하나에만 붙는다(같은 이름·같은 날짜가 먼저).
 */
export function matchReturned(deposits, marks = []) {
  const hit = new Set();
  const score = (d, m) => (d.date === m.date ? 0 : 2) + (merchantKey(d.merchant) === merchantKey(m.merchant) ? 0 : 1);
  for (const m of marks) {
    const best = deposits
      .filter((d) => !hit.has(d) && d.amount === m.amount && dayDiff(d.date, m.date) <= 1)
      .sort((a, b) => score(a, m) - score(b, m))[0];
    if (best) hit.add(best);
  }
  return hit;
}

/**
 * 「지출에서 빼기」 표시(marks: {date, time, amount, merchant}) → 뺄 결제들.
 * 받은 돈과 같은 방식: 금액이 같고 날짜가 ±1일이면 같은 결제로 보고(문자로 잡힌 결제가 나중에
 * 뱅크샐러드 행으로 바뀌어 시각·가게 이름이 달라져도 빠진 채로), 같은 날·같은 시각·같은 이름이 먼저.
 */
export function matchExcluded(records, marks = []) {
  const hit = new Set();
  const score = (r, m) => (r.date === m.date ? 0 : 4) + (merchantKey(r.merchant) === merchantKey(m.merchant) ? 0 : 2) + (m.time && r.time === m.time ? 0 : 1);
  for (const m of marks) {
    const best = records
      .filter((r) => !hit.has(r) && r.amount === m.amount && dayDiff(r.date, m.date) <= 1)
      .sort((a, b) => score(a, m) - score(b, m))[0];
    if (best) hit.add(best);
  }
  return hit;
}

/** Date → KST 기준 {year, month, day, ymd} */
export function kstParts(date = new Date()) {
  const shifted = new Date(date.getTime() + KST_OFFSET_MS);
  const year = shifted.getUTCFullYear();
  const month = shifted.getUTCMonth() + 1;
  const day = shifted.getUTCDate();
  const pad = (n) => String(n).padStart(2, '0');
  return {
    year,
    month,
    day,
    ymd: `${year}-${pad(month)}-${pad(day)}`,
    hhmm: `${pad(shifted.getUTCHours())}:${pad(shifted.getUTCMinutes())}`,
  };
}

/** 이번 달 조회 구간 (CODEF는 YYYYMMDD 형식을 씁니다) */
export function currentMonthRange(now = new Date()) {
  const { year, month, day, ymd } = kstParts(now);
  const pad = (n) => String(n).padStart(2, '0');
  return {
    startDate: `${year}${pad(month)}01`,
    endDate: `${year}${pad(month)}${pad(day)}`,
    startYmd: `${year}-${pad(month)}-01`,
    endYmd: ymd,
    daysElapsed: day,
    daysInMonth: new Date(Date.UTC(year, month, 0)).getUTCDate(),
  };
}

/** 지난달 구간 (고정비 예상 금액용) */
export function previousMonthRange(now = new Date()) {
  const { year, month } = kstParts(now);
  const y = month === 1 ? year - 1 : year;
  const m = month === 1 ? 12 : month - 1;
  const pad = (n) => String(n).padStart(2, '0');
  return {
    startYmd: `${y}-${pad(m)}-01`,
    endYmd: `${y}-${pad(m)}-${pad(new Date(Date.UTC(y, m, 0)).getUTCDate())}`,
  };
}

/** KST 기준 "YYYY-MM" */
export function monthKey(now = new Date()) {
  const { year, month } = kstParts(now);
  return `${year}-${String(month).padStart(2, '0')}`;
}

/** "2026-08" → 그 달 마지막 순간(KST 8/31 23:59:59.999)의 Date — 지난 달 요약을 "그 달이 끝난 시점"으로 계산할 때 */
export function monthEnd(month) {
  const [y, m] = String(month).split('-').map(Number);
  return new Date(Date.UTC(y, m, 1) - KST_OFFSET_MS - 1);
}

/** "2026-08" → "2026-07" */
export function prevMonthKey(month) {
  const [y, m] = String(month).split('-').map(Number);
  return m === 1 ? `${y - 1}-12` : `${y}-${String(m - 1).padStart(2, '0')}`;
}

/**
 * 원장에 저장된 예산 설정(ledger.budgetConfig) → 이번 달에 적용할 예산.
 * budgetMonth("YYYY-MM")가 있으면 그 달에만 적용하고 다른 달엔 0 — 그래서 매달 1일(KST)에 자동으로 초기화된다.
 * 없으면 매달 같은 예산(예전 설정 호환).
 */
export function budgetFor(cfg = {}, now = new Date()) {
  const amount = Number(cfg.budget) || 0;
  const only = String(cfg.budgetMonth ?? '').trim();
  if (!only) return amount;
  return only === monthKey(now) ? amount : 0;
}

export const BUDGET_MAX = 100000000;

/**
 * 앱 설정 화면에서 보낸 예산 → 원장에 저장할 설정. 보낸 달(KST)에만 적용된다
 * (2026-09-25 사용자: "앱에서 설정, 매달 자동 리셋"). 0이면 이번 달 예산 없음.
 * "1,500,000원" 같은 문자열도 받는다. 잘못된 값이면 { error }.
 */
export function budgetConfigFromApp(input, now = new Date()) {
  // 숫자·문자열만 받는다(Number([])·Number(true) 같은 형변환으로 0·1이 되는 걸 막으려고)
  const raw = typeof input === 'string' ? input.replace(/[,\s원]/g, '') : input;
  const amount = (typeof raw === 'number' || (typeof raw === 'string' && raw !== '')) ? Number(raw) : NaN;
  if (!Number.isInteger(amount) || amount < 0 || amount > BUDGET_MAX) {
    return { error: '예산은 0원부터 1억원까지 원 단위 정수로 입력하세요' };
  }
  return { budget: amount, budgetMonth: monthKey(now), setAt: now.toISOString(), source: 'app' };
}

/**
 * @param {Array} records normalize.js가 만든 레코드 배열
 * @param {object} opts { now, budget, recentLimit, deposits, returnedMarks, fixedRules, excludedMarks, categoryRules }
 *   deposits: 들어온 돈 목록(merge.js mergeDeposits), returnedMarks: 「받은 돈」에서 체크한 표시,
 *   fixedRules: 사용자가 추가한 고정비 규칙({merchant, amount}) — 셋 다 원장(marks.js)에 저장된다.
 */
export function buildSummary(records, opts = {}) {
  const now = opts.now ?? new Date();
  const budget = Number(opts.budget) || 0;
  const recentLimit = opts.recentLimit ?? 20;
  const range = currentMonthRange(now);
  const nowKst = kstParts(now);

  // 이번 달 구간 밖의 레코드는 버립니다 (CODEF가 여유분을 더 줄 수 있음)
  const inRange = records.filter((r) => r.date >= range.startYmd && r.date <= range.endYmd);

  // 중복 제거: 같은 날짜+시각+금액+가맹점이면 한 건으로 봅니다
  // 「카테고리 바꾸기」로 사용자가 정한 카테고리 — 가게 이름이 같으면(merchantKey) 규칙·뱅크샐러드 분류보다 먼저
  const userCategory = new Map((opts.categoryRules ?? []).map((r) => [merchantKey(r.merchant), r.category]));
  // 이름이 달라도 바꾼 그 결제 자체(금액 같고 ±1일)는 그 카테고리로 — 문자로 바꿔 둔 줄이 뱅크샐러드 행(다른 가게 이름)으로
  // 바뀌어도 풀리지 않게(문자 "아이파킹주식회사" ↔ 뱅크샐러드 "KCP_결제" 같은 경우, 2026-11-26 점검)
  const occurrences = (opts.categoryRules ?? []).flatMap((r) => (r.tx ?? []).map((t) => ({ ...t, category: r.category })));
  const categoryByOccurrence = (rec) => occurrences.find((t) => t.amount === rec.amount && dayDiff(t.date, rec.date) <= 1)?.category;
  const seen = new Set();
  const deduped = [];
  for (const r of inRange) {
    // 같은 문자가 두 번 들어온 것만 한 건으로 — 뱅크샐러드 기록은 같은 시각·금액·가게라도 진짜 두 번 결제일 수 있다
    // (2026-05-16 19:18 6,500원 두 줄이 하나로 합쳐져 덜 셌던 것, 2026-11-26 점검)
    if (r.origin === 'sms') {
      const key = `${r.date}|${r.time}|${r.amount}|${r.merchant}`;
      if (seen.has(key)) continue;
      seen.add(key);
    }
    const mine = userCategory.get(merchantKey(r.merchant)) ?? categoryByOccurrence(r);
    deduped.push(mine ? { ...r, category: mine, categoryByUser: true } : { ...r, category: exactCategory(r.merchant) ?? r.category ?? categorize(r.merchant) });
  }
  // 「지출에서 빼기」로 사용자가 뺀 결제 — 합계·카테고리·캘린더·고정비 어디에도 안 세고, 앱이 되돌릴 수 있게 따로 목록으로
  const excludedSet = matchExcluded(deduped, opts.excludedMarks);
  const unique = deduped.filter((r) => !excludedSet.has(r));
  const excluded = deduped.filter((r) => excludedSet.has(r))
    .sort((a, b) => `${b.date}${b.time}`.localeCompare(`${a.date}${a.time}`));
  const excludedTotal = excluded.reduce((sum, r) => sum + r.amount, 0);

  // 받은 돈: 이번 달 입금 목록 + 체크한 것은 '돌려받은 돈' 음수 내역으로 합계에서 뺀다
  const salaries = (opts.deposits ?? []).filter(isExcludedDeposit);
  const monthDeposits = (opts.deposits ?? [])
    .filter((d) => d.date >= range.startYmd && d.date <= range.endYmd && !isExcludedDeposit(d) && !isMovedSalary(d, salaries))
    .sort((a, b) => `${b.date}${b.time}`.localeCompare(`${a.date}${a.time}`));
  const returnedSet = matchReturned(monthDeposits, opts.returnedMarks);
  const toItem = (d) => ({
    id: depositId(d), date: d.date, time: d.time, amount: d.amount, merchant: d.merchant, source: d.source,
    returned: returnedSet.has(d), ...(d.excludeReason ? { reason: d.excludeReason } : {}),
  });
  // 숨긴 입금(excludeReason — 충전·내 계좌끼리·자산 등록)은 따로 — 앱이 맨 아래에 접어서 보여주고, 거기서도 체크할 수 있다
  const deposits = monthDeposits.filter((d) => !d.excludeReason).map(toItem);
  const hiddenDeposits = monthDeposits.filter((d) => d.excludeReason).map(toItem);
  const returnedRecords = monthDeposits.filter((d) => returnedSet.has(d)).map((d) => ({
    date: d.date, time: d.time, amount: -d.amount, merchant: d.merchant, source: d.source,
    kind: 'returned', installment: 0, category: RETURNED_CATEGORY, origin: 'returned',
  }));
  const returnedTotal = returnedRecords.reduce((sum, r) => sum - r.amount, 0);
  const all = [...unique, ...returnedRecords];

  let total = 0;
  let cardTotal = 0;
  let bankTotal = 0;
  const byCategoryMap = new Map();
  const byDayMap = new Map();
  const bySourceMap = new Map();

  for (const r of all) {
    total += r.amount;
    if (r.kind === 'card') cardTotal += r.amount;
    else if (r.kind !== 'returned') bankTotal += r.amount;

    const cat = byCategoryMap.get(r.category) ?? { name: r.category, amount: 0, count: 0 };
    cat.amount += r.amount;
    cat.count += 1;
    byCategoryMap.set(r.category, cat);

    byDayMap.set(r.date, (byDayMap.get(r.date) ?? 0) + r.amount);

    if (r.kind === 'returned') continue; // 결제수단별 합계는 쓴 돈만
    const src = bySourceMap.get(r.source) ?? { name: r.source, amount: 0, count: 0 };
    src.amount += r.amount;
    src.count += 1;
    bySourceMap.set(r.source, src);
  }

  // 지출 없는 날도 0으로 채워서 막대그래프가 끊기지 않게
  const byDay = [];
  for (let d = 1; d <= range.daysElapsed; d++) {
    const ymd = `${range.startYmd.slice(0, 8)}${String(d).padStart(2, '0')}`;
    byDay.push({ date: ymd, amount: byDayMap.get(ymd) ?? 0 });
  }

  const byCategory = [...byCategoryMap.values()].sort((a, b) => b.amount - a.amount);
  const bySource = [...bySourceMap.values()].sort((a, b) => b.amount - a.amount);

  // 이번 달 전체 내역(최신순) — 앱 캘린더가 날짜별 상세를 그린다. recent는 그 앞부분(옛 앱 호환).
  const transactions = [...all]
    .sort((a, b) => `${b.date}${b.time}`.localeCompare(`${a.date}${a.time}`));
  const recent = transactions.slice(0, recentLimit);

  const dailyAverage = range.daysElapsed > 0 ? Math.round(total / range.daysElapsed) : 0;
  const todayTotal = byDayMap.get(range.endYmd) ?? 0;

  const widgetTotal =
    total -
    byCategory
      .filter((c) => WIDGET_EXCLUDE_CATEGORIES.includes(c.name))
      .reduce((sum, c) => sum + c.amount, 0);

  // 고정비 화면용: 이번 달 안에서(recentLimit에 안 잘리는 unique 전체 기준) 이미
  // 나갔는지 확인. 아직 안 나갔으면 "예정" — 날짜가 안 됐을 뿐 문제는 아니다.
  // pending이어도 amount는 채운다 — 지난달 같은 항목의 실제 결제액(원장에 70일치가 있어
  // records에 지난달 기록도 같이 들어온다), 없으면 f.expectedAmount. isEstimated로 실제
  // 결제 금액과 구분하고, expectedFrom으로 예상치의 출처를 알린다.
  const fixedHit = (f) => (r) => {
    if (!(r.amount > 0)) return false; // 취소·환불(음수)은 "나갔다"로 보지 않는다
    const upper = String(r.merchant ?? '').toUpperCase();
    if (!f.keywords.some((k) => upper.includes(k.toUpperCase()))) return false;
    if (f.amountMin != null && r.amount < f.amountMin) return false;
    if (f.amountMax != null && r.amount > f.amountMax) return false;
    return true;
  };
  const prev = previousMonthRange(now);
  const lastMonth = records.filter((r) => r.date >= prev.startYmd && r.date <= prev.endYmd);
  // 결제 한 건은 고정비 한 항목에만 — 정해 둔 고정비와 직접 추가한 고정비가 같은 결제를 같이 잡아 두 번 세던 것(2026-11-26 점검:
  // 에스케이텔레콤 69,000원이 「핸드폰 요금」과 「에스케이텔레콤 (주)」 둘 다로 잡힘)
  const claimed = new Set();
  const claim = (r) => { if (r) claimed.add(r); return r; };
  const presetFixed = FIXED_EXPENSES.map((f) => {
    const match = claim(unique.find((r) => !claimed.has(r) && fixedHit(f)(r)));
    if (match) return { name: f.name, status: 'paid', amount: match.amount, date: match.date, isEstimated: false, merchant: match.merchant };
    const last = claim(lastMonth.filter((r) => !claimed.has(r) && fixedHit(f)(r)).sort((a, b) => b.date.localeCompare(a.date))[0]);
    return {
      name: f.name,
      status: 'pending',
      amount: last ? last.amount : f.expectedAmount ?? null,
      date: null,
      isEstimated: true,
      expectedFrom: last ? 'lastMonth' : 'preset',
    };
  });
  // 사용자가 지출 내역에서 골라 추가한 고정비 — 가게 이름이 같으면 매달 자동으로 고정비가 된다.
  // 같은 가게에서 한 달에 여러 번 결제했으면 고를 때 금액과 가장 가까운 것 하나.
  const manualFixed = (opts.fixedRules ?? []).map((rule) => {
    const key = merchantKey(rule.merchant);
    const closest = (list) => claim(list
      .filter((r) => !claimed.has(r) && r.amount > 0 && merchantKey(r.merchant) === key)
      .sort((a, b) => Math.abs(a.amount - rule.amount) - Math.abs(b.amount - rule.amount))[0]);
    const match = closest(unique);
    if (match) return { name: rule.merchant, status: 'paid', amount: match.amount, date: match.date, isEstimated: false, merchant: match.merchant, manual: true };
    const last = closest(lastMonth);
    return {
      name: rule.merchant,
      status: 'pending',
      amount: last ? last.amount : rule.amount,
      date: null,
      isEstimated: true,
      expectedFrom: last ? 'lastMonth' : 'preset',
      merchant: rule.merchant,
      manual: true,
    };
  });
  const fixedExpenses = [...presetFixed, ...manualFixed];
  const fixedExpensesTotal = fixedExpenses.reduce((sum, f) => sum + (f.amount ?? 0), 0);

  // 이달 예상 = 고정비를 뺀 생활비만 지금 속도로 한 달치로 늘리고 + 이번 달 고정비 전체(아직 안 나간 것도 예상액으로).
  // 월세처럼 한 번 나가는 돈까지 "매일 쓴 돈"으로 늘리면 월초에 크게 부풀고 월세 전엔 작게 나와서(2026-09-27 사용자와 정함).
  const fixedPaid = fixedExpenses.filter((f) => f.status === 'paid').reduce((sum, f) => sum + (f.amount ?? 0), 0);
  const projectedMonth = range.daysElapsed > 0
    ? Math.round(((total - fixedPaid) / range.daysElapsed) * range.daysInMonth) + fixedExpensesTotal
    : 0;

  return {
    updatedAt: new Date(now.getTime()).toISOString(),
    updatedAtKst: `${nowKst.ymd} ${nowKst.hhmm}`,
    periodStart: range.startYmd,
    periodEnd: range.endYmd,
    daysElapsed: range.daysElapsed,
    daysInMonth: range.daysInMonth,
    total,
    widgetTotal,
    cardTotal,
    bankTotal,
    todayTotal,
    transactionCount: unique.length,
    dailyAverage,
    projectedMonth,
    budget,
    budgetRemaining: budget > 0 ? budget - total : 0,
    budgetUsedRatio: budget > 0 ? Math.min(total / budget, 2) : 0,
    byCategory,
    byDay,
    bySource,
    recent,
    transactions,
    fixedExpenses,
    fixedExpensesTotal,
    deposits,
    hiddenDeposits,
    returnedTotal,
    excluded,
    excludedTotal,
    categoryOptions: CATEGORY_OPTIONS,
  };
}
