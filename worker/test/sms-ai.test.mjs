import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseSms, buildAiRequest, applyAiResult, AI_MODEL } from '../src/sms.js';

const at = new Date('2026-09-25T12:40:00+09:00');
const ai = (over) => ({ is_payment: true, direction: 'approval', amount_krw: 12000, foreign_currency: null, foreign_amount: null, merchant: '스타벅스', month: 9, day: 25, hour: 12, minute: 30, installment_months: null, ...over });
// 규칙이 못 읽는 가상의 "바뀐 양식" (금액 뒤에 '원'이 없고 승인 대신 '사용')
const WEIRD = '[Web발신]\n현대카드 사용알림\n김*섭님\n09/25 12:30\n12,000 일시불\n스타벅스';

test('규칙이 못 읽은 현대/국민 문자는 retryable로 표시된다 (AI 보완 대상)', () => {
  const r = parseSms(WEIRD, { receivedAt: at });
  assert.equal(r.kind, 'ignore');
  assert.equal(r.retryable, true);
});

test('광고·안내·다른 카드사 문자는 retryable이 아니다 (AI로 안 보냄)', () => {
  for (const t of ['[Web발신]\n(광고)[현대카드] 이벤트', '[Web발신]\n신한카드 사용\n12,000', '[Web발신]\n[KB] 출금 예정 안내 50,000']) {
    assert.notEqual(parseSms(t, { receivedAt: at }).retryable, true, t);
  }
});

test('AI 요청: 지정 모델·엄격한 JSON 스키마·원문 포함', () => {
  const req = buildAiRequest(WEIRD);
  assert.equal(req.model, AI_MODEL);
  assert.equal(req.response_format.json_schema.strict, true);
  assert.equal(req.messages[1].content, WEIRD);
});

test('AI 결과를 레코드로 (카드사 구분은 코드가, aiParsed 표시)', () => {
  const r = applyAiResult(WEIRD, ai(), { receivedAt: at });
  assert.deepEqual(r.record, {
    date: '2026-09-25', time: '12:30', amount: 12000, merchant: '스타벅스', source: '현대카드', kind: 'card',
    installment: 0, origin: 'sms', timeEstimated: false, aiParsed: true,
  });
});

test('AI가 문자에 없는 금액을 말하면 버린다 (지어내기 방지)', () => {
  assert.match(applyAiResult(WEIRD, ai({ amount_krw: 13000 }), { receivedAt: at }).reason, /문자에 없는 금액/);
});

test('AI가 결제가 아니라고 하거나 입금이면 버린다', () => {
  assert.equal(applyAiResult(WEIRD, ai({ is_payment: false }), { receivedAt: at }).kind, 'ignore');
  assert.equal(applyAiResult(WEIRD, ai({ direction: 'deposit' }), { receivedAt: at }).kind, 'ignore');
});

test('AI 가맹점이 문자에 없으면 "가맹점 미상"으로', () => {
  assert.equal(applyAiResult(WEIRD, ai({ merchant: '투썸플레이스' }), { receivedAt: at }).record.merchant, '가맹점 미상');
});

test('AI 출금: 은행으로 분류하고 본인이체 제외 규칙을 적용한다', () => {
  const bank = '[Web발신]\n[KB] 09/25 12:30\n123***45\n김일섭\n이체출금액 300,000\n';
  assert.match(applyAiResult(bank, ai({ direction: 'withdrawal', amount_krw: 300000, merchant: '김일섭' }), { receivedAt: at, bankExcludes: ['김일섭'] }).reason, /제외/);
  const r = applyAiResult(bank.replace('김일섭', 'SK텔레콤'), ai({ direction: 'withdrawal', amount_krw: 300000, merchant: 'SK텔레콤' }), { receivedAt: at });
  assert.equal(r.record.source, '국민은행');
  assert.equal(r.record.kind, 'bank');
});

test('AI 해외결제: 환율 없으면 needsFx, 있으면 환산', () => {
  const t = '[Web발신]\n현대카드 해외사용\n김*섭님\n09/25 01:10\n$ 9.99 USD\nNETFLIX';
  const a = ai({ amount_krw: null, foreign_currency: 'USD', foreign_amount: 9.99, merchant: 'NETFLIX', hour: 1, minute: 10 });
  assert.deepEqual(applyAiResult(t, a, { receivedAt: at }), { kind: 'needsFx', currency: 'USD' });
  const r = applyAiResult(t, a, { receivedAt: at, fxRates: { USD: 1400 } });
  assert.equal(r.record.amount, 13986);
  assert.equal(r.record.estimated, true);
});

test('AI 시각이 없으면 받은 시각을 쓴다', () => {
  const r = applyAiResult(WEIRD, ai({ month: null, day: null, hour: null, minute: null }), { receivedAt: at });
  assert.equal(r.record.time, '12:40');
  assert.equal(r.record.timeEstimated, true);
});

test('AI 취소는 음수', () => {
  assert.equal(applyAiResult(WEIRD, ai({ direction: 'cancel' }), { receivedAt: at }).record.amount, -12000);
});
