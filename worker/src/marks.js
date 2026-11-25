/**
 * 앱에서 체크한 표시를 원장에 저장한다 — POST /webhook/expense-marks.
 *
 * - 받은 돈: {"type":"returned","deposit":{date,time,amount,merchant},"on":true|false}
 *   체크한 입금은 '돌려받은 돈'으로 이번 달 지출에서 빠진다(aggregate.js matchReturned).
 * - 고정비: {"type":"fixed","merchant":"넷플릭스","amount":17000,"on":true|false}
 *   가게 이름으로 저장해 매달 반복된다(2026-09-27 사용자 결정 "매달 반복").
 *
 * - 지출에서 빼기: {"type":"excluded","tx":{date,time,amount,merchant},"on":true|false}
 *   지출이 아닌 결제(내 다른 계좌로 옮긴 돈, 빌려준 돈 등)를 사용자가 직접 뺀다(aggregate.js matchExcluded).
 *   2026-11-25 사용자: "애매한 건들이 있어서 지출 내역에서 지출로 안 잡을 수 있도록 수동으로 뺄 수 있는 기능".
 *
 * - 카테고리 바꾸기: {"type":"category","merchant":"헨지스에너지","category":"주유","tx":{date,amount},"on":true|false}
 *   가게 이름(merchantKey가 같은 결제)으로 기억해 이번 달·지난 달·앞으로 모두 그 카테고리로(aggregate.js).
 *   2026-11-26 사용자: "카테고리 직접 바꾸기".
 *
 * 저장 위치: ledger.returnedMarks [{date, amount, merchant, markedAt}], ledger.fixedRules [{merchant, amount, addedAt}],
 *           ledger.excludedMarks [{date, time, amount, merchant, markedAt}]
 */

import { merchantKey } from './aggregate.js';
import { FIXED_EXPENSES, CATEGORY_OPTIONS } from './categories.js';

const MARK_KEEP_DAYS = 400; // 원장과 같은 기간만 기억한다(merge.js LEDGER_KEEP_DAYS — 지난 달 요약에도 돌려받은 돈이 남게)
export const FIXED_RULES_MAX = 30;
export const EXCLUDED_MARKS_MAX = 500;
export const CATEGORY_RULES_MAX = 300;

const isYmd = (v) => typeof v === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(v) && !Number.isNaN(Date.parse(`${v}T00:00:00Z`));
const isAmount = (v) => Number.isInteger(v) && v > 0 && v <= 100000000;
// 지출에서 빼기는 취소·환불(음수) 줄도 뺄 수 있게
const isSignedAmount = (v) => Number.isInteger(v) && v !== 0 && Math.abs(v) <= 100000000;
const isHhmm = (v) => typeof v === 'string' && /^\d{2}:\d{2}$/.test(v);
const cleanMerchant = (v) => (typeof v === 'string' ? v.normalize('NFKC').trim().slice(0, 100) : '');

/** 이미 목록에 있는 고정비(categories.js)에 걸리는 결제인지 — 같은 걸 두 번 세지 않게 */
function presetFixedFor(merchant, amount) {
  const upper = merchant.toUpperCase();
  return FIXED_EXPENSES.find((f) => f.keywords.some((k) => upper.includes(k.toUpperCase()))
    && (f.amountMin == null || amount >= f.amountMin) && (f.amountMax == null || amount <= f.amountMax));
}

/**
 * 요청 본문을 검사해 ledger를 고친다. 잘못된 요청이면 { error }, 아니면 { ok: true }.
 * ledger는 그 자리에서 바뀐다(n8n staticData).
 */
export function applyMark(ledger, body, now = new Date()) {
  if (!body || typeof body !== 'object') return { error: '요청 본문이 없습니다' };
  if (typeof body.on !== 'boolean') return { error: 'on은 true 또는 false여야 합니다' };
  const keepFrom = new Date(now.getTime() - MARK_KEEP_DAYS * 86400000).toISOString().slice(0, 10);

  if (body.type === 'returned') {
    const d = body.deposit;
    if (!d || typeof d !== 'object' || !isYmd(d.date) || !isAmount(d.amount)) return { error: '입금 정보(date, amount)가 올바르지 않습니다' };
    const mark = { date: d.date, amount: d.amount, merchant: cleanMerchant(d.merchant) };
    const marks = (ledger.returnedMarks || []).filter((m) => m.date >= keepFrom);
    const same = (m) => m.amount === mark.amount && m.date === mark.date && merchantKey(m.merchant) === merchantKey(mark.merchant);
    const near = (m) => m.amount === mark.amount && Math.abs(Date.parse(m.date) - Date.parse(mark.date)) <= 86400000;
    if (body.on) {
      if (!marks.some(same)) marks.push({ ...mark, markedAt: now.toISOString() });
    } else {
      // 문자→뱅크샐러드로 입금 정보가 바뀌었어도 풀 수 있게, 똑같은 게 없으면 ±1일 같은 금액 하나를 푼다
      const idx = marks.findIndex(same) >= 0 ? marks.findIndex(same) : marks.findIndex(near);
      if (idx >= 0) marks.splice(idx, 1);
    }
    ledger.returnedMarks = marks;
    return { ok: true };
  }

  if (body.type === 'fixed') {
    const merchant = cleanMerchant(body.merchant);
    const key = merchantKey(merchant);
    if (!key) return { error: '가게 이름이 비어 있습니다' };
    const rules = ledger.fixedRules || [];
    const idx = rules.findIndex((r) => merchantKey(r.merchant) === key);
    if (!body.on) {
      if (idx >= 0) rules.splice(idx, 1);
      ledger.fixedRules = rules;
      return { ok: true };
    }
    if (!isAmount(body.amount)) return { error: '금액이 올바르지 않습니다' };
    const preset = presetFixedFor(merchant, body.amount);
    if (preset) return { error: `이미 고정비(${preset.name})로 잡혀 있어요` };
    if (idx >= 0) rules[idx] = { ...rules[idx], amount: body.amount };
    else if (rules.length >= FIXED_RULES_MAX) return { error: `고정비는 ${FIXED_RULES_MAX}개까지 추가할 수 있어요` };
    else rules.push({ merchant, amount: body.amount, addedAt: now.toISOString() });
    ledger.fixedRules = rules;
    return { ok: true };
  }

  if (body.type === 'excluded') {
    const t = body.tx;
    if (!t || typeof t !== 'object' || !isYmd(t.date) || !isSignedAmount(t.amount)) return { error: '결제 정보(date, amount)가 올바르지 않습니다' };
    const mark = { date: t.date, time: isHhmm(t.time) ? t.time : '', amount: t.amount, merchant: cleanMerchant(t.merchant) };
    const marks = (ledger.excludedMarks || []).filter((m) => m.date >= keepFrom);
    const same = (m) => m.amount === mark.amount && m.date === mark.date && (m.time || '') === mark.time && merchantKey(m.merchant) === merchantKey(mark.merchant);
    const near = (m) => m.amount === mark.amount && Math.abs(Date.parse(m.date) - Date.parse(mark.date)) <= 86400000;
    if (body.on) {
      if (!marks.some(same)) {
        if (marks.length >= EXCLUDED_MARKS_MAX) return { error: `지출에서 뺀 내역은 ${EXCLUDED_MARKS_MAX}건까지예요` };
        marks.push({ ...mark, markedAt: now.toISOString() });
      }
    } else {
      // 문자로 잡혔던 결제가 뱅크샐러드 행으로 바뀌어(시각·가게 이름이 달라져도) 되돌릴 수 있게 — 받은 돈과 같은 방식
      const idx = marks.findIndex(same) >= 0 ? marks.findIndex(same) : marks.findIndex(near);
      if (idx >= 0) marks.splice(idx, 1);
    }
    ledger.excludedMarks = marks;
    return { ok: true };
  }

  if (body.type === 'category') {
    const merchant = cleanMerchant(body.merchant);
    const key = merchantKey(merchant);
    if (!key) return { error: '가게 이름이 비어 있습니다' };
    const rules = ledger.categoryRules || [];
    // 바꾼 그 결제(금액·날짜)도 같이 기억 — 문자 줄이 뱅크샐러드 행(다른 가게 이름)으로 바뀌어도 그 결제는 그 카테고리로
    const t = body.tx && typeof body.tx === 'object' && isYmd(body.tx.date) && isSignedAmount(body.tx.amount) ? { date: body.tx.date, amount: body.tx.amount } : null;
    const sameTx = (x) => t && x.amount === t.amount && Math.abs(Date.parse(x.date) - Date.parse(t.date)) <= 86400000;
    let idx = rules.findIndex((r) => merchantKey(r.merchant) === key);
    if (idx < 0 && t) idx = rules.findIndex((r) => (r.tx ?? []).some(sameTx));
    if (!body.on) {
      if (idx >= 0) rules.splice(idx, 1);
      ledger.categoryRules = rules;
      return { ok: true };
    }
    const category = typeof body.category === 'string' ? body.category.normalize('NFKC').trim() : '';
    if (!CATEGORY_OPTIONS.includes(category)) return { error: '고를 수 없는 카테고리예요' };
    const keepTx = (list) => [...(list ?? []).filter((x) => !sameTx(x)), ...(t ? [t] : [])].slice(-20);
    if (idx >= 0) rules[idx] = { ...rules[idx], category, tx: keepTx(rules[idx].tx), addedAt: now.toISOString() };
    else if (rules.length >= CATEGORY_RULES_MAX) return { error: `카테고리 바꾸기는 ${CATEGORY_RULES_MAX}곳까지예요` };
    else rules.push({ merchant, category, tx: keepTx([]), addedAt: now.toISOString() });
    ledger.categoryRules = rules;
    return { ok: true };
  }

  return { error: 'type은 returned, fixed, excluded, category 중 하나여야 합니다' };
}
