/**
 * 앱에서 체크한 표시를 원장에 저장한다 — POST /webhook/expense-marks.
 *
 * - 받은 돈: {"type":"returned","deposit":{date,time,amount,merchant},"on":true|false}
 *   체크한 입금은 '돌려받은 돈'으로 이번 달 지출에서 빠진다(aggregate.js matchReturned).
 * - 고정비: {"type":"fixed","merchant":"넷플릭스","amount":17000,"on":true|false}
 *   가게 이름으로 저장해 매달 반복된다(2026-09-27 사용자 결정 "매달 반복").
 *
 * 저장 위치: ledger.returnedMarks [{date, amount, merchant, markedAt}], ledger.fixedRules [{merchant, amount, addedAt}]
 */

import { merchantKey } from './aggregate.js';
import { FIXED_EXPENSES } from './categories.js';

const MARK_KEEP_DAYS = 400; // 원장과 같은 기간만 기억한다(merge.js LEDGER_KEEP_DAYS — 지난 달 요약에도 돌려받은 돈이 남게)
export const FIXED_RULES_MAX = 30;

const isYmd = (v) => typeof v === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(v) && !Number.isNaN(Date.parse(`${v}T00:00:00Z`));
const isAmount = (v) => Number.isInteger(v) && v > 0 && v <= 100000000;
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

  return { error: 'type은 returned 또는 fixed여야 합니다' };
}
