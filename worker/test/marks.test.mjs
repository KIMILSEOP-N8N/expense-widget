import { test } from 'node:test';
import assert from 'node:assert/strict';
import { applyMark } from '../src/marks.js';
import { buildSummary, RETURNED_CATEGORY } from '../src/aggregate.js';
import { mergeDeposits, summarizeLedger, coveredMonths } from '../src/merge.js';

const now = new Date('2026-09-27T12:00:00+09:00');
const spend = (over) => ({ date: '2026-09-20', time: '19:00', amount: 50000, merchant: '고깃집', source: '현대카드', kind: 'card', installment: 0, category: '식비', ...over });
const dep = (over) => ({ date: '2026-09-21', time: '10:00', amount: 20000, merchant: '이지은', source: '국민은행', ...over });

test('체크한 입금만 "돌려받은 돈" 줄로 합계에서 빠진다', () => {
  const s = buildSummary([spend()], {
    now, deposits: [dep(), dep({ merchant: '(주)회사', amount: 3200000 })],
    returnedMarks: [{ date: '2026-09-21', amount: 20000, merchant: '이지은' }],
  });
  assert.equal(s.total, 30000);
  assert.equal(s.returnedTotal, 20000);
  assert.equal(s.widgetTotal, 30000);
  assert.deepEqual(s.byCategory.map((c) => [c.name, c.amount]), [['식비', 50000], [RETURNED_CATEGORY, -20000]]);
  assert.deepEqual(s.bySource.map((c) => c.name), ['현대카드']);
  assert.equal(s.cardTotal, 50000);
  assert.equal(s.bankTotal, 0);
  assert.equal(s.transactionCount, 1);
  assert.equal(s.transactions[0].category, RETURNED_CATEGORY);
  assert.equal(s.transactions[0].amount, -20000);
  assert.deepEqual(s.deposits.map((d) => [d.merchant, d.returned]), [['이지은', true], ['(주)회사', false]]);
  assert.equal(s.byDay.find((d) => d.date === '2026-09-21').amount, -20000);
});

test('월급(주식회사 페이지원) 입금은 받은 돈 목록에도 숨긴 입금에도 안 나온다', () => {
  const s = buildSummary([], { now, deposits: [dep(), dep({ merchant: '주식회사페이지원', amount: 2654970 }), dep({ merchant: '(주) 페이지원', amount: 100, excludeReason: '충전' })] });
  assert.deepEqual(s.deposits.map((d) => d.merchant), ['이지은']);
  assert.deepEqual(s.hiddenDeposits, []);
});

test('월급을 내 다른 계좌로 옮긴 것(같은 금액, 3일 안 내 계좌끼리)도 안 나온다', () => {
  const salary = dep({ merchant: '주식회사페이지원', amount: 2654970, date: '2026-09-23' });
  const moved = dep({ merchant: '김일섭', amount: 2654970, date: '2026-09-23', excludeReason: '내 계좌끼리' });
  const otherMove = dep({ merchant: '김일섭', amount: 70000, date: '2026-09-23', excludeReason: '내 계좌끼리' });
  const lateMove = dep({ merchant: '김일섭', amount: 2654970, date: '2026-09-27', excludeReason: '내 계좌끼리' });
  const friendSame = dep({ merchant: '친구', amount: 2654970, date: '2026-09-23' });
  const s = buildSummary([], { now, deposits: [salary, moved, otherMove, lateMove, friendSame] });
  assert.deepEqual(s.deposits.map((d) => d.merchant), ['친구']);
  assert.deepEqual(s.hiddenDeposits.map((d) => [d.amount, d.date]), [[2654970, '2026-09-27'], [70000, '2026-09-23']]);
});

test('걸러낸 입금은 숨긴 입금(hiddenDeposits)에 이유와 함께 오고, 거기서 체크해도 돌려받은 돈으로 빠진다', () => {
  const s = buildSummary([spend()], {
    now, deposits: [dep(), dep({ merchant: '김*섭', amount: 64290, excludeReason: '충전' })],
    returnedMarks: [{ date: '2026-09-21', amount: 64290, merchant: '김*섭' }],
  });
  assert.deepEqual(s.deposits.map((d) => [d.merchant, d.returned]), [['이지은', false]]);
  assert.deepEqual(s.hiddenDeposits.map((d) => [d.merchant, d.reason, d.returned]), [['김*섭', '충전', true]]);
  assert.equal(s.returnedTotal, 64290);
  assert.equal(s.deposits[0].reason, undefined);
});

test('문자로 체크한 입금이 뱅크샐러드 내보내기(다른 시각·적요, 하루 차이)로 바뀌어도 체크가 유지된다', () => {
  const marks = [{ date: '2026-09-21', amount: 20000, merchant: '이지은' }];
  const s = buildSummary([], { now, deposits: [dep({ date: '2026-09-22', time: '00:01', merchant: '이지은(카카오페이)' })], returnedMarks: marks });
  assert.equal(s.returnedTotal, 20000);
  // 한 표시는 입금 하나에만
  const two = buildSummary([], { now, deposits: [dep(), dep({ time: '11:00' })], returnedMarks: marks });
  assert.equal(two.returnedTotal, 20000);
  // 지난달 입금은 이번 달 목록·합계에 안 들어간다
  const old = buildSummary([], { now, deposits: [dep({ date: '2026-08-31' })], returnedMarks: [{ date: '2026-08-31', amount: 20000, merchant: '이지은' }] });
  assert.equal(old.deposits.length, 0);
  assert.equal(old.returnedTotal, 0);
});

test('직접 추가한 고정비는 가게 이름으로 매달 잡히고, 여러 번 결제했으면 고른 금액과 가까운 것', () => {
  const rules = [{ merchant: '넷플릭스', amount: 17000 }, { merchant: '헬스장', amount: 70000 }];
  const s = buildSummary([
    spend({ merchant: '넷플릭스', amount: 5000, date: '2026-09-03' }),
    spend({ merchant: '넷플릭스', amount: 17000, date: '2026-09-05' }),
    spend({ merchant: '헬스장', amount: 66000, date: '2026-08-10' }),
  ], { now, fixedRules: rules });
  const manual = s.fixedExpenses.filter((f) => f.manual);
  assert.deepEqual(manual.map((f) => [f.name, f.status, f.amount, f.date, f.expectedFrom ?? null]), [
    ['넷플릭스', 'paid', 17000, '2026-09-05', null],
    ['헬스장', 'pending', 66000, null, 'lastMonth'],
  ]);
  const none = buildSummary([], { now, fixedRules: [rules[1]] }).fixedExpenses.find((f) => f.manual);
  assert.equal(none.amount, 70000);
  assert.equal(none.expectedFrom, 'preset');
});

test('mergeDeposits: 내보내기 기간 안의 문자 입금은 같은 금액·±1일 뱅크샐러드 입금과 짝지어 버린다', () => {
  const range = { start: '2026-09-01', end: '2026-09-25' };
  const exportedAt = '2026-09-25T20:00:00+09:00';
  const out = mergeDeposits({
    banksalad: [dep({ date: '2026-09-22', merchant: '이지은 카카오' })],
    sms: [dep(), dep({ amount: 9000, date: '2026-09-10' }), dep({ amount: 7000, date: '2026-09-25', time: '19:00' }), dep({ amount: 5000, date: '2026-09-26' })],
    range, exportedAt,
  });
  assert.deepEqual(out.map((d) => d.amount), [20000, 7000, 5000]);
});

test('applyMark: 받은 돈 체크·해제', () => {
  const ledger = {};
  const d = { date: '2026-09-21', time: '10:00', amount: 20000, merchant: '이지은' };
  assert.deepEqual(applyMark(ledger, { type: 'returned', deposit: d, on: true }, now), { ok: true });
  applyMark(ledger, { type: 'returned', deposit: d, on: true }, now); // 두 번 눌러도 하나
  assert.equal(ledger.returnedMarks.length, 1);
  // 뱅크샐러드로 바뀐 같은 입금(하루 차이, 다른 적요)으로 해제해도 풀린다
  applyMark(ledger, { type: 'returned', deposit: { ...d, date: '2026-09-22', merchant: '이지은 카카오' }, on: false }, now);
  assert.equal(ledger.returnedMarks.length, 0);
  // 보관 기간(400일) 지난 표시는 정리
  ledger.returnedMarks = [{ date: '2025-08-01', amount: 1, merchant: 'x' }];
  applyMark(ledger, { type: 'returned', deposit: d, on: true }, now);
  assert.deepEqual(ledger.returnedMarks.map((m) => m.date), ['2026-09-21']);
});

test('applyMark: 고정비 추가·빼기, 이미 있는 고정비는 거절', () => {
  const ledger = {};
  assert.deepEqual(applyMark(ledger, { type: 'fixed', merchant: '넷플릭스', amount: 17000, on: true }, now), { ok: true });
  applyMark(ledger, { type: 'fixed', merchant: ' 넷플릭스 ', amount: 13500, on: true }, now);
  assert.deepEqual(ledger.fixedRules.map((r) => [r.merchant, r.amount]), [['넷플릭스', 13500]]);
  assert.match(applyMark(ledger, { type: 'fixed', merchant: 'SK텔레콤', amount: 23100, on: true }, now).error, /통신비/);
  applyMark(ledger, { type: 'fixed', merchant: '넷플릭스', on: false }, now);
  assert.equal(ledger.fixedRules.length, 0);
});

test('applyMark: 잘못된 요청은 거절', () => {
  for (const body of [
    null, {}, { type: 'returned', on: 'yes' },
    { type: 'returned', deposit: { date: '9/21', amount: 1 }, on: true },
    { type: 'returned', deposit: { date: '2026-09-21', amount: 0 }, on: true },
    { type: 'fixed', merchant: '  ', amount: 1000, on: true },
    { type: 'fixed', merchant: '헬스장', amount: 1.5, on: true },
    { type: 'budget', on: true },
  ]) assert.ok(applyMark({}, body, now).error, JSON.stringify(body));
});

test('summarizeLedger: 원장의 입금·표시·고정비 규칙이 요약에 반영된다', () => {
  const s = summarizeLedger({
    records: [spend()], smsRecords: [], deposits: [dep()], smsDeposits: [dep({ amount: 8000, date: '2026-09-27' })],
    returnedMarks: [{ date: '2026-09-27', amount: 8000, merchant: '이지은' }], fixedRules: [{ merchant: '고깃집', amount: 50000 }],
  }, { now });
  assert.equal(s.total, 42000);
  assert.equal(s.deposits.length, 2);
  assert.equal(s.fixedExpenses.find((f) => f.manual).status, 'paid');
});

test('월별: 보관 중인 달 목록·월별 합계·지난달 날짜별 금액, 그리고 지난 달 요약(?month)', () => {
  const ledger = {
    records: [
      spend({ date: '2026-07-10', amount: 100000 }), spend({ date: '2026-08-05', amount: 200000 }),
      spend({ date: '2026-08-31', amount: 50000 }), spend({ date: '2026-09-20', amount: 30000 }),
      spend({ date: '2026-06-20', amount: 999 }), // 6월은 20일부터만 불러와서 일부 — 목록에서 뺀다
    ],
    coverageStart: '2026-06-20', lastRange: { start: '2026-06-20', end: '2026-09-27' }, smsRecords: [],
    returnedMarks: [{ date: '2026-08-06', amount: 20000, merchant: '이지은' }],
    deposits: [dep({ date: '2026-08-06' })],
  };
  const s = summarizeLedger(ledger, { now });
  assert.deepEqual(s.monthlyTotals, [
    { month: '2026-07', total: 100000 }, { month: '2026-08', total: 230000 }, { month: '2026-09', total: 30000, partial: true },
  ]);
  assert.equal(s.lastMonthByDay.length, 31);
  assert.equal(s.lastMonthByDay.reduce((t, d) => t + d.amount, 0), 230000);
  assert.equal(s.pastMonth, undefined);

  const aug = summarizeLedger(ledger, { now, month: '2026-08' });
  assert.equal(aug.pastMonth, true);
  assert.equal(aug.total, 230000);
  assert.equal(aug.returnedTotal, 20000);
  assert.equal(aug.daysElapsed, 31);
  assert.equal(aug.periodEnd, '2026-08-31');
  assert.equal(aug.budget, 0);
  assert.equal(aug.lastMonthByDay.reduce((t, d) => t + d.amount, 0), 100000);
  assert.equal(aug.monthlyTotals.length, 3);
});

test('월별: 옛 원장(coverageStart 없음)은 마지막 파일 기간 시작부터, 보관 기간(400일) 밖은 뺀다', () => {
  assert.deepEqual(coveredMonths({ lastRange: { start: '2026-09-01', end: '2026-09-27' } }, now), ['2026-09']);
  // 400일 전(2025-08-23)은 1일이 아니라 8월은 일부 — 9월부터
  assert.equal(coveredMonths({ coverageStart: '2024-01-01' }, now)[0], '2025-09');
});

// ── 지출에서 빼기(2026-11-25) ──
test('지출에서 뺀 결제는 합계·카테고리·캘린더·건수에서 빠지고 excluded 목록으로 따로 온다', () => {
  const s = buildSummary([spend(), spend({ merchant: '최*롱', amount: 1250000, time: '15:28', source: '국민은행', kind: 'bank', category: '이체/송금' })], {
    now, excludedMarks: [{ date: '2026-09-20', time: '15:28', amount: 1250000, merchant: '최*롱' }],
  });
  assert.equal(s.total, 50000);
  assert.equal(s.transactionCount, 1);
  assert.equal(s.bankTotal, 0);
  assert.deepEqual(s.byCategory.map((c) => c.name), ['식비']);
  assert.equal(s.byDay.find((d) => d.date === '2026-09-20').amount, 50000);
  assert.deepEqual(s.excluded.map((t) => [t.merchant, t.amount]), [['최*롱', 1250000]]);
  assert.equal(s.excludedTotal, 1250000);
  assert.ok(!s.transactions.some((t) => t.merchant === '최*롱'));
});

test('지출에서 빼기: 문자로 잡혔던 결제가 뱅크샐러드 행(다른 시각·이름, 하루 차이)으로 바뀌어도 빠진 채로, 같은 금액 두 건 중 하나만', () => {
  const s = buildSummary([
    spend({ date: '2026-09-21', time: '09:00', merchant: '뱅크샐러드 표기', amount: 30000 }),
    spend({ date: '2026-09-25', time: '12:00', merchant: '다른 날 같은 금액', amount: 30000 }),
  ], { now, excludedMarks: [{ date: '2026-09-20', time: '23:50', amount: 30000, merchant: '문자 표기' }] });
  assert.deepEqual(s.excluded.map((t) => t.date), ['2026-09-21']);
  assert.equal(s.total, 30000);
});

test('지출에서 빼기: 고정비로 잡히던 결제를 빼면 그 고정비는 아직 안 나간 것으로', () => {
  const rent = spend({ merchant: '유탑트윈팰리스입주자', amount: 111400, kind: 'bank', source: '국민은행', category: '주거/공과금' });
  const on = buildSummary([rent], { now });
  const off = buildSummary([rent], { now, excludedMarks: [{ date: rent.date, time: rent.time, amount: rent.amount, merchant: rent.merchant }] });
  assert.equal(on.fixedExpenses.find((f) => f.name === '관리비').status, 'paid');
  assert.equal(off.fixedExpenses.find((f) => f.name === '관리비').status, 'pending');
});

test('applyMark: 지출에서 빼기·되돌리기(문자→뱅크샐러드로 바뀌어도 ±1일 같은 금액이면 되돌린다), 취소 줄(음수)도 뺄 수 있다', () => {
  const ledger = {};
  assert.deepEqual(applyMark(ledger, { type: 'excluded', tx: { date: '2026-09-20', time: '15:28', amount: 1250000, merchant: '최*롱' }, on: true }, now), { ok: true });
  applyMark(ledger, { type: 'excluded', tx: { date: '2026-09-20', time: '15:28', amount: 1250000, merchant: '최*롱' }, on: true }, now);
  assert.equal(ledger.excludedMarks.length, 1);
  assert.equal(ledger.excludedMarks[0].time, '15:28');
  applyMark(ledger, { type: 'excluded', tx: { date: '2026-09-21', time: '09:00', amount: 1250000, merchant: '뱅크샐러드 표기' }, on: false }, now);
  assert.equal(ledger.excludedMarks.length, 0);
  assert.deepEqual(applyMark(ledger, { type: 'excluded', tx: { date: '2026-09-22', amount: -5000, merchant: '취소' }, on: true }, now), { ok: true });
  assert.match(applyMark(ledger, { type: 'excluded', tx: { date: '2026-09-22', amount: 0 }, on: true }, now).error, /결제 정보/);
  assert.match(applyMark(ledger, { type: 'excluded', tx: null, on: true }, now).error, /결제 정보/);
});

test('summarizeLedger: 원장의 지출에서 빼기 표시가 요약에 반영된다', () => {
  const ledger = { records: [spend(), spend({ merchant: '출금', amount: 200500, time: '10:05' })], excludedMarks: [{ date: '2026-09-20', time: '10:05', amount: 200500, merchant: '출금' }] };
  const s = summarizeLedger(ledger, { now });
  assert.equal(s.total, 50000);
  assert.equal(s.excluded.length, 1);
});

// ── 카테고리 바꾸기(2026-11-26) ──
test('카테고리 바꾸기: 가게 이름이 같은 결제는 사용자가 정한 카테고리로(표시 categoryByUser), 다른 가게는 그대로', () => {
  const s = buildSummary([spend({ merchant: '헨지스에너지', category: '자동차' }), spend({ merchant: '헨지스 에너지!', amount: 1000, time: '20:00' }), spend()], {
    now, categoryRules: [{ merchant: '헨지스에너지', category: '주유' }],
  });
  assert.deepEqual(s.transactions.map((t) => [t.merchant, t.category, !!t.categoryByUser]),
    [['헨지스 에너지!', '주유', true], ['헨지스에너지', '주유', true], ['고깃집', '식비', false]]);
  assert.deepEqual(s.byCategory.map((c) => [c.name, c.amount]), [['주유', 51000], ['식비', 50000]]);
  assert.ok(s.categoryOptions.includes('주유') && s.categoryOptions.includes('기타') && !s.categoryOptions.includes('간편결제'));
});

test('applyMark: 카테고리 바꾸기·다시 바꾸기·원래대로, 목록에 없는 카테고리는 거절', () => {
  const ledger = {};
  assert.deepEqual(applyMark(ledger, { type: 'category', merchant: '헨지스에너지', category: '주유', on: true }, now), { ok: true });
  applyMark(ledger, { type: 'category', merchant: '헨지스 에너지', category: '자동차', on: true }, now);
  assert.deepEqual(ledger.categoryRules.map((r) => [r.merchant, r.category]), [['헨지스에너지', '자동차']]);
  assert.match(applyMark(ledger, { type: 'category', merchant: 'x', category: '없는카테고리', on: true }, now).error, /고를 수 없는/);
  applyMark(ledger, { type: 'category', merchant: '헨지스에너지', on: false }, now);
  assert.equal(ledger.categoryRules.length, 0);
});

test('summarizeLedger: 원장의 카테고리 규칙이 지난 달 요약에도 반영된다', () => {
  const ledger = { records: [spend({ date: '2026-08-10', merchant: '아무가게', category: '기타' })], categoryRules: [{ merchant: '아무가게', category: '생활' }], coverageStart: '2026-08-01' };
  const s = summarizeLedger(ledger, { now, month: '2026-08' });
  assert.equal(s.transactions[0].category, '생활');
});

// ── 2026-11-26 점검 반영 ──
test('고정비: 결제 한 건은 한 항목에만 — 정해 둔 휴대폰 요금이 잡은 결제를 직접 추가한 같은 가게 규칙이 또 잡지 않는다', () => {
  const phone = spend({ merchant: '에스케이텔레콤 (주)', amount: 51000, source: '카카오페이 간편결제', kind: 'pay', category: '통신' });
  const s = buildSummary([phone], { now, fixedRules: [{ merchant: '에스케이텔레콤 (주)', amount: 69000 }] });
  const hits = s.fixedExpenses.filter((f) => f.status === 'paid' && f.amount === 51000);
  assert.deepEqual(hits.map((f) => f.name), ['핸드폰 요금 (카카오페이)']);
  assert.equal(s.fixedExpenses.find((f) => f.manual).status, 'pending');
});

test('카테고리 바꾸기: 바꾼 그 결제는 가게 이름이 다른 뱅크샐러드 행(금액 같고 ±1일)으로 바뀌어도 그 카테고리', () => {
  const ledger = {};
  applyMark(ledger, { type: 'category', merchant: '아이파킹주식회사', category: '교통', tx: { date: '2026-09-20', amount: 11700 }, on: true }, now);
  const s = buildSummary([spend({ merchant: 'KCP_결제', amount: 11700, date: '2026-09-21', category: '기타' }), spend({ merchant: 'KCP_결제', amount: 3000, time: '11:00' })], { now, categoryRules: ledger.categoryRules });
  assert.deepEqual(s.transactions.map((t) => [t.amount, t.category, !!t.categoryByUser]), [[11700, '교통', true], [3000, '식비', false]]);
  // 뱅크샐러드 행에서 「원래 카테고리로」 — 이름이 달라도 그 결제로 규칙을 찾아 푼다
  applyMark(ledger, { type: 'category', merchant: 'KCP_결제', tx: { date: '2026-09-21', amount: 11700 }, on: false }, now);
  assert.equal(ledger.categoryRules.length, 0);
});
