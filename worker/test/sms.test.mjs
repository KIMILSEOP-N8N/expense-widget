import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseSms, recoverFromInbox } from '../src/sms.js';
import { mergeLedger, summarizeLedger, coverageOf, addCoverage, checkHealth } from '../src/merge.js';
import { normalizeBanksaladRows } from '../src/banksalad.js';

const at = new Date('2026-09-24T12:40:00+09:00');
const parse = (t, o = {}) => parseSms(t, { receivedAt: at, ...o });

// 공개 저장소(dulssencard)에 실린 실제 현대카드 문자 — 날짜·시각이 없는 양식
const HYUNDAI_NO_TIME = '[Web발신]\n[현대카드]-승인\n김재*님\n1,500원(일시불)\n마노핀익스프레스신림\n누적:354,220원';
// 공개 저장소(fankimm/card)에 실린 실제 현대카드 양식(날짜·시각 있음, 헤더 문구만 바꿈)
const HYUNDAI_WITH_TIME = '[Web발신]\n[현대카드] 승인\r\n9427 김*섭님\r\n08/13 11:42\r\n14,000원 일시불\r\n루나아시아';
const KB_CARD = '[Web발신]\nKB국민카드1*2*승인\n김*섭님\n09/24 12:30\n12,000원 일시불\n스타벅스 강남점\n누적1,234,567원';
const KB_BANK_OUT = '[Web발신]\n[KB]09/24 12:31\n123456**789\n카카오페이\n출금\n64,290\n잔액1,234,567';

test('현대카드: 날짜 없는 양식은 받은 시각을 쓰고, 누적 금액을 결제액으로 읽지 않는다', () => {
  const r = parse(HYUNDAI_NO_TIME);
  assert.equal(r.kind, 'record');
  assert.deepEqual(r.record, {
    date: '2026-09-24', time: '12:40', amount: 1500, merchant: '마노핀익스프레스신림',
    source: '현대카드', kind: 'card', installment: 0, origin: 'sms', timeEstimated: true,
  });
});

test('현대카드: 날짜·시각이 있으면 그걸 쓴다', () => {
  const r = parse(HYUNDAI_WITH_TIME);
  assert.equal(r.record.date, '2026-08-13');
  assert.equal(r.record.time, '11:42');
  assert.equal(r.record.amount, 14000);
  assert.equal(r.record.merchant, '루나아시아');
  assert.equal(r.record.timeEstimated, false);
});

test('현대카드: 취소는 음수', () => {
  const r = parse(HYUNDAI_WITH_TIME.replace('] 승인', '] 취소'));
  assert.equal(r.record.amount, -14000);
});

test('KB국민카드 승인', () => {
  const r = parse(KB_CARD);
  assert.equal(r.record.source, 'KB국민카드');
  assert.equal(r.record.amount, 12000);
  assert.equal(r.record.merchant, '스타벅스 강남점');
  assert.equal(r.record.date, '2026-09-24');
});

test('할부 개월 수를 읽는다', () => {
  const r = parse(KB_CARD.replace('일시불', '03개월'));
  assert.equal(r.record.installment, 3);
});

test('국민은행 출금: 잔액 줄·계좌번호 줄을 금액·가게로 읽지 않는다', () => {
  const r = parse(KB_BANK_OUT);
  assert.deepEqual(r.record, {
    date: '2026-09-24', time: '12:31', amount: 64290, merchant: '카카오페이',
    source: '국민은행', kind: 'bank', installment: 0, origin: 'sms', timeEstimated: false,
  });
});

test('국민은행: 한 줄에 "출금 12,000원"이 붙은 양식도 읽는다', () => {
  const r = parse('[Web발신]\n[KB]09/24 12:31\n123***45\nSK텔레콤\n출금 23,100원\n잔액 500,000원');
  assert.equal(r.record.amount, 23100);
  assert.equal(r.record.merchant, 'SK텔레콤');
});

test('국민은행: 입금은 받은 돈(deposit)으로, 본인 이름 입금은 숨긴 입금(내 계좌끼리)으로', () => {
  const dep = parse('[Web발신]\n[KB]09/24 12:31\n123456**789\n이지은\n입금\n23,500\n잔액1,234,567');
  assert.equal(dep.kind, 'deposit');
  assert.deepEqual(dep.record, { date: '2026-09-24', time: '12:31', amount: 23500, merchant: '이지은', source: '국민은행', origin: 'sms', timeEstimated: false });
  assert.equal(parse('[Web발신]\n[KB]09/24 12:31\n123***45\n박서준\n입금 42,000원\n잔액 500,000원').record.amount, 42000);
  assert.equal(parse('[Web발신]\n[KB]09/24 12:31\n123***45\n김일섭\n입금\n100,000', { bankExcludes: ['김일섭'] }).record.excludeReason, '내 계좌끼리');
});

test('국민은행: 카드대금·본인이체(설정한 이름)는 제외', () => {
  assert.match(parse(KB_BANK_OUT.replace('카카오페이', '현대카드')).reason, /제외/);
  assert.match(parse(KB_BANK_OUT.replace('카카오페이', '김일섭'), { bankExcludes: ['김일섭'] }).reason, /제외/);
});

test('결제 문자가 아닌 것은 무시한다', () => {
  for (const t of [
    '[Web발신]\n(광고)[현대카드] 분양 안내\n실입주금 1억원부터',
    '[Web발신]\n[현대카드] 당월 결제 예정 금액 안내\n- 결제 예정 금액 : 316,224원',
    '[Web발신] 테스트', '[연결테스트] 무시해도 되는 테스트 메시지', '',
  ]) assert.equal(parse(t).kind, 'ignore', t);
  assert.equal(parseSms(undefined).kind, 'ignore');
});

test('[Web발신]이 붙은 마케팅·안내·스팸은 결제로 잡지 않는다', () => {
  const samples = {
    '대출 스팸(승인+금액)': '[Web발신]\n고객님 대출 승인되었습니다\n5,000,000원\n지금 바로 신청',
    '현대카드 대출 마케팅': '[Web발신]\n[현대카드] 장기카드대출 승인 안내\n김*섭님\n3,000,000원\n금리 우대',
    '보험 출금 예정': '[Web발신]\n[KB]09/25 출금 예정 안내\n삼성화재\n출금\n50,000',
    '쇼핑몰 입금 안내': '[Web발신]\n무통장 입금 안내\n입금하실 금액 30,000원\n국민 123-45',
    '인증번호': '[Web발신]\n[KB국민카드] 인증번호 [123456]를 입력하세요',
    '택배': '[Web발신]\nCJ대한통운 택배 배송 예정 안내',
    '다른 카드사 승인': '[Web발신]\n신한카드 승인\n김*섭님\n09/24 12:00\n12,000원 일시불\n편의점',
    '다른 은행 출금': '[Web발신]\n[신한]09/24 12:00\n110-***-123\n출금\n12,000',
    '현대카드 명세서': '[Web발신]\n[현대카드] 9월 명세서\n청구금액 1,234,567원',
    '이벤트': '[Web발신]\n[현대카드] 이벤트 당첨! 5,000원 캐시백 승인',
  };
  for (const [label, text] of Object.entries(samples)) {
    assert.equal(parse(text).kind, 'ignore', label);
  }
});

test('엄격해진 규칙에서도 진짜 결제 문자는 그대로 읽힌다', () => {
  for (const t of [HYUNDAI_NO_TIME, HYUNDAI_WITH_TIME, KB_CARD, KB_BANK_OUT]) assert.equal(parse(t).kind, 'record', t);
  assert.equal(parse('[Web발신]\n현대 네이버 해외승인\n김*섭님\n09/24 21:31\nUSD 22.12\nRAILWAY').kind, 'needsFx');
});

test('연말 문자가 연초에 오면 작년 날짜', () => {
  const r = parseSms(KB_CARD.replace('09/24 12:30', '12/31 23:50'), { receivedAt: new Date('2027-01-01T00:10:00+09:00') });
  assert.equal(r.record.date, '2026-12-31');
});

test('전각 문자도 읽는다', () => {
  const r = parse(KB_BANK_OUT.replace('카카오페이', 'ＳＫ텔레콤'));
  assert.equal(r.record.merchant, 'SK텔레콤');
});

// 2026-09-24 실제로 받은 현대카드 해외승인 문자
const HYUNDAI_FOREIGN = '[Web발신]\n현대 네이버 해외승인\n김*섭님\n09/24 21:31\nUSD 22.12\nRAILWAY';

test('해외승인: 환율이 없으면 needsFx로 통화를 알려준다', () => {
  assert.deepEqual(parse(HYUNDAI_FOREIGN), { kind: 'needsFx', currency: 'USD' });
});

test('해외승인: 환율을 주면 원화 추정액 레코드가 된다', () => {
  const r = parse(HYUNDAI_FOREIGN, { fxRates: { USD: 1364.77 } });
  assert.deepEqual(r.record, {
    date: '2026-09-24', time: '21:31', amount: 30189, merchant: 'RAILWAY', source: '현대카드', kind: 'card',
    installment: 0, origin: 'sms', timeEstimated: false,
    foreignCurrency: 'USD', foreignAmount: 22.12, fxRate: 1364.77, estimated: true,
  });
});

test('해외승인 취소는 음수, "22.12 USD" 순서도 읽는다', () => {
  const r = parse(HYUNDAI_FOREIGN.replace('해외승인', '해외승인취소').replace('USD 22.12', '22.12 USD'), { fxRates: { USD: 1000 } });
  assert.equal(r.record.amount, -22120);
});

// ── 병합 ──
const bs = (date, amount, merchant = 'X') => ({ date, time: '12:00', amount, merchant, source: '뱅크샐러드', kind: 'card', installment: 0 });
const sm = (date, time, amount, merchant = 'Y') => ({ date, time, amount, merchant, source: '현대카드', kind: 'card', installment: 0, origin: 'sms' });
const range = { start: '2026-09-01', end: '2026-09-24' };
const exportedAt = '2026-09-24T19:00:00+09:00';

test('병합: 뱅크샐러드 기간 안의 같은 금액(±1일) 문자는 빼서 두 번 세지 않는다', () => {
  const out = mergeLedger({ banksalad: [bs('2026-09-10', 12000)], sms: [sm('2026-09-11', '00:10', 12000)], range, exportedAt });
  assert.equal(out.length, 1);
  assert.equal(out[0].source, '뱅크샐러드');
});

test('병합: 내보낸 뒤에 온 문자는 남긴다', () => {
  const out = mergeLedger({ banksalad: [], sms: [sm('2026-09-24', '20:30', 5000), sm('2026-09-25', '09:00', 7000)], range, exportedAt });
  assert.deepEqual(out.map((r) => r.amount), [5000, 7000]);
});

test('병합: 짝 없는 문자는 내보내기 24시간 전 이후면 남기고(동기화 지연), 더 오래됐으면 버린다', () => {
  const out = mergeLedger({ banksalad: [], sms: [sm('2026-09-24', '10:00', 3000), sm('2026-09-15', '10:00', 64290)], range, exportedAt });
  assert.deepEqual(out.map((r) => r.amount), [3000]);
});

test('병합: 같은 금액 문자 두 건이 뱅크샐러드 한 건과만 짝지어진다', () => {
  const out = mergeLedger({ banksalad: [bs('2026-09-24', 4000)], sms: [sm('2026-09-24', '12:00', 4000), sm('2026-09-24', '18:30', 4000)], range, exportedAt });
  assert.equal(out.length, 2);
});

test('병합: 뱅크샐러드 내보내기가 없으면 문자만으로 계산', () => {
  const out = mergeLedger({ banksalad: [], sms: [sm('2026-09-24', '12:00', 4000)], range: null });
  assert.equal(out.length, 1);
});

test('병합: 해외 추정액 문자는 며칠 뒤 올라온 뱅크샐러드 실제 청구(가게 이름 일치)와 짝지어 빠진다', () => {
  const est = { ...sm('2026-09-20', '21:31', 30189, 'RAILWAY'), estimated: true };
  const out = mergeLedger({ banksalad: [bs('2026-09-23', 30912, 'RAILWAY.COM')], sms: [est], range, exportedAt });
  assert.deepEqual(out.map((r) => r.amount), [30912]);
});

test('병합: 해외 추정액 문자는 짝이 없으면 오래됐어도 남긴다 (뱅크샐러드에 아직 안 올라옴)', () => {
  const est = { ...sm('2026-09-15', '10:00', 30189, 'RAILWAY'), estimated: true };
  const out = mergeLedger({ banksalad: [bs('2026-09-15', 5000, '편의점')], sms: [est], range, exportedAt });
  assert.equal(out.length, 2);
});

const bankSms = (date, time, amount, merchant) => ({ date, time, amount, merchant, source: '국민은행', kind: 'bank', installment: 0, origin: 'sms' });

test('병합: 내보내기 직전의 페이 충전 문자는 뱅크샐러드 결제액과 금액이 달라도 버린다 (충전+결제 이중 계산 방지)', () => {
  const out = mergeLedger({
    banksalad: [bs('2026-09-24', 69000, '에스케이텔레콤 (주)')],
    sms: [bankSms('2026-09-24', '13:25', 64290, '카카오페이')],
    range, exportedAt,
  });
  assert.deepEqual(out.map((r) => r.amount), [69000]);
});

test('병합: 내보낸 뒤의 페이 충전 문자는 다음 내보내기 전까지 남긴다', () => {
  const out = mergeLedger({ banksalad: [], sms: [bankSms('2026-09-24', '20:30', 10000, '네이버페이충전')], range, exportedAt });
  assert.equal(out.length, 1);
});

test('병합: 같은 결제의 카드 문자·은행 문자(5분 안, 같은 금액)는 은행 쪽을 버린다', () => {
  const out = mergeLedger({
    banksalad: [],
    sms: [sm('2026-09-25', '12:30', 8000, '김밥천국'), bankSms('2026-09-25', '12:31', 8000, '김밥천국'), bankSms('2026-09-25', '18:00', 8000, '다른가게')],
    range: null,
  });
  assert.deepEqual(out.map((r) => `${r.kind}:${r.merchant}`), ['card:김밥천국', 'bank:다른가게']);
});

test('현대카드: "현대 네이버 승인" 양식(2026-09-25~)은 님 없는 주인 이름 줄을 가게로 읽지 않는다', () => {
  const r = parse('[Web발신]\n현대 네이버 승인\n김*섭\n6,100원 일시불\n09/30 12:23\n숨커피');
  assert.equal(r.kind, 'record');
  assert.equal(r.record.merchant, '숨커피');
  assert.equal(r.record.amount, 6100);
  assert.equal(r.record.date, '2026-09-30');
});

// 2026-10-02: 10/1–10/2만 담긴 파일을 불러오자 9월 문자가 9월 뱅크샐러드 기록과 짝지어지지 않아 두 번 세졌다
const sepCov = { start: '2026-08-01', end: '2026-09-30', exportedAt: '2026-09-30T18:00:00+09:00' };
const octCov = { start: '2026-10-01', end: '2026-10-02', exportedAt: '2026-10-02T18:39:00+09:00' };

test('병합: 뒤에 짧은 기간만 불러와도, 앞서 불러온 기간의 문자는 그 기간 뱅크샐러드와 짝지어 빠진다', () => {
  const out = mergeLedger({
    banksalad: [bs('2026-09-26', 13200), bs('2026-10-01', 5000)],
    sms: [sm('2026-09-26', '18:19', 13200), sm('2026-10-01', '23:37', 5000)],
    coverage: [sepCov, octCov],
  });
  assert.deepEqual(out.map((r) => r.source), ['뱅크샐러드', '뱅크샐러드']);
});

test('병합: 앞선 기간의 페이 충전 문자(PAYCO결제 포함)는 버리고, 그 기간 끝 무렵 짝 없는 문자는 남긴다', () => {
  const out = mergeLedger({
    banksalad: [],
    sms: [bankSms('2026-09-30', '14:36', 10000, 'PAYCO결제'), bankSms('2026-09-27', '20:05', 10000, '카카오페이'), sm('2026-09-30', '21:42', 2500, 'GS25')],
    coverage: [sepCov, octCov],
  });
  assert.deepEqual(out.map((r) => r.merchant), ['GS25']);
});

test('병합: 불러온 기간 사이의 빈 날 문자는 뱅크샐러드에 없으니 남긴다', () => {
  const out = mergeLedger({ banksalad: [], sms: [sm('2026-08-15', '12:00', 7000)], coverage: [{ ...sepCov, start: '2026-09-01' }] });
  assert.equal(out.length, 1);
});

test('불러온 기간: 예전 원장은 마지막 파일 + 그 앞(마지막 기록일까지)으로 짐작하고, 새 파일은 겹치는 부분을 덮는다', () => {
  const old = { coverageStart: '2025-09-27', lastRange: { start: '2026-10-01', end: '2026-10-02' }, exportedAt: octCov.exportedAt,
    records: [bs('2026-09-30', 7890), bs('2026-10-02', 9800)] };
  assert.deepEqual(coverageOf(old), [
    { start: '2025-09-27', end: '2026-09-30', exportedAt: '2026-09-30T23:59:59+09:00' },
    { start: '2026-10-01', end: '2026-10-02', exportedAt: octCov.exportedAt },
  ]);
  const next = addCoverage(coverageOf(old), { start: '2026-09-15', end: '2026-10-05' }, '2026-10-05T20:00:00+09:00', '2025-09-30');
  assert.deepEqual(next.map((c) => `${c.start}~${c.end}`), ['2025-09-27~2026-09-14', '2026-09-15~2026-10-05']);
  assert.deepEqual(coverageOf({ ...old, coverage: next }), next);
});

test('요약: 출처 정보와 7일 기준 stale', () => {
  const ledger = { records: [bs('2026-09-10', 10000)], smsRecords: [sm('2026-09-24', '20:30', 5000)], lastRange: range, exportedAt };
  const s = summarizeLedger(ledger, { now: new Date('2026-09-24T21:00:00+09:00') });
  assert.equal(s.total, 15000);
  assert.equal(s.dataSource, 'banksalad+sms');
  assert.equal(s.sourceStatus[1].rows, 1);
  assert.equal(s.stale, false);
  assert.equal(summarizeLedger(ledger, { now: new Date('2026-10-02T21:00:00+09:00') }).stale, true);
});

// ── 2026-11-26: 카드대금·이체로 나간 돈이 계좌 출금 문자로 지출에 잡히던 것, 한 줄 취소 문자 ──
test('카드대금 안내 문자는 결제가 아니라 cardBill(받은 날짜·금액)', () => {
  const r = parseSms('[Web발신]\n[KB국민카드]김*섭님 12/01 카드대금 550,325원(11/19기준) https://m.kbcard.com/z/a1', { receivedAt: new Date('2026-11-24T09:00:00+09:00') });
  assert.deepEqual(r, { kind: 'cardBill', record: { date: '2026-11-24', amount: 550325, source: 'KB국민카드' } });
});

test('현대카드 한 줄 양식: 취소는 받은 날 음수로, 사용은 문자에 적힌 날로', () => {
  const at = new Date('2026-11-21T10:05:00+09:00');
  const c = parseSms('[Web발신]\n[현대카드] 김*섭님 11/20 신세계프라퍼티코엑스몰 사용 44,700원 취소처리되었습니다', { receivedAt: at });
  assert.equal(c.kind, 'record');
  assert.deepEqual([c.record.date, c.record.time, c.record.amount, c.record.merchant, c.record.source], ['2026-11-21', '10:05', -44700, '신세계프라퍼티코엑스몰', '현대카드']);
  const u = parseSms('[Web발신]\n[현대카드] 김*섭님 11/03 카카오 - (주)안다르 사용 101,600원 승인', { receivedAt: at });
  assert.deepEqual([u.record.date, u.record.amount, u.record.merchant], ['2026-11-03', 101600, '카카오 - (주)안다르']);
});

test('병합: 카드대금 안내와 같은 금액의 계좌 출금 문자(31일 안)·뱅크샐러드 출금 이체와 같은 문자(±1일)는 지출에서 뺀다', () => {
  const out = mergeLedger({
    banksalad: [],
    sms: [bankSms('2026-11-24', '10:18', 550325, '출금'), bankSms('2026-11-20', '09:13', 500000, '출금'), bankSms('2026-11-25', '12:00', 30000, '출금'), sm('2026-11-24', '11:00', 550325, '카드결제')],
    range: null,
    transfersOut: [{ date: '2026-11-20', time: '09:13', amount: 500000, merchant: '450903', reason: '이체' }],
    cardBills: [{ date: '2026-11-24', amount: 550325, source: 'KB국민카드' }],
  });
  assert.deepEqual(out.map((r) => `${r.kind}:${r.amount}`), ['bank:30000', 'card:550325']);
});

test('뱅크샐러드: 지출로 안 센 출금 이체는 transfersOut으로 따로 온다(들어온 이체·고정비 이체는 제외)', () => {
  const { transfersOut, records } = normalizeBanksaladRows([
    { 날짜: 46346, 시간: 0.38, 타입: '이체', 대분류: '이체', 소분류: '미분류', 내용: '45090301429787', 금액: -500000, 화폐: 'KRW', 결제수단: 'KB종합통장-저축예금' },
    { 날짜: 46338, 시간: 0.5, 타입: '이체', 대분류: '카드대금', 소분류: '미분류', 내용: '현대카드대금', 금액: -1660803, 화폐: 'KRW', 결제수단: 'KB종합통장-저축예금' },
    { 날짜: 46338, 시간: 0.5, 타입: '이체', 대분류: '이체', 소분류: '미분류', 내용: '친구', 금액: 30000, 화폐: 'KRW', 결제수단: 'KB종합통장-저축예금' },
  ]);
  assert.deepEqual(transfersOut.map((t) => [t.date, t.amount, t.reason]), [['2026-11-20', 500000, '이체'], ['2026-11-12', 1660803, '카드대금']]);
  assert.equal(records.length, 0);
});

test('수집함 다시 읽기: 카드대금 안내와 AI가 버린 한 줄 취소 문자를 찾는다(AI가 이미 읽은 것·계좌 문자는 건드리지 않음)', () => {
  const inbox = [
    { id: 'a', receivedAt: '2026-11-24T00:00:00Z', text: '[Web발신]\n[KB국민카드]김*섭님 12/01 카드대금 550,325원(11/19기준)', result: 'ignored: AI: 결제 아님(other)' },
    { id: 'b', receivedAt: '2026-11-21T01:05:00Z', text: '[Web발신]\n[현대카드] 김*섭님 11/20 신세계프라퍼티코엑스몰 사용 44,700원 취소처리되었습니다', result: 'ignored: AI: 결제 아님(cancel)' },
    { id: 'c', receivedAt: '2026-11-12T05:20:00Z', text: '[Web발신]\n[현대카드] 김*섭님 11/03 네이버페이 사용 31,200원 취소처리되었습니다', result: 'parsed-ai' },
  ];
  const r = recoverFromInbox(inbox);
  assert.deepEqual(r.cardBills.map((b) => [b.date, b.amount]), [['2026-11-24', 550325]]);
  assert.deepEqual(r.records.map((x) => [x.id, x.amount]), [['b', -44700]]);
});

test('수집함 다시 읽기: 이미 읽은 카드 문자도 돌려줘서, "김*섭"으로 저장된 가게 이름을 원문으로 바로잡을 수 있다', () => {
  const inbox = [{ id: 'd', receivedAt: '2026-11-23T03:19:00Z', text: '[Web발신]\n현대 네이버 승인\n김*섭\n4,900원 일시불\n11/23 12:19\n배스킨라빈스', result: 'parsed' }];
  const { parsed } = recoverFromInbox(inbox);
  assert.deepEqual(parsed.map((p) => [p.date, p.time, p.amount, p.merchant]), [['2026-11-23', '12:19', 4900, '배스킨라빈스']]);
});

test('점검: 수집함에선 읽혔는데 기록에 없는 문자, 가게 이름을 못 읽은 문자를 알려준다', () => {
  const text = '[Web발신]\n현대 네이버 승인\n김*섭\n4,900원 일시불\n11/23 12:19\n배스킨라빈스';
  const inbox = [{ receivedAt: '2026-11-23T03:19:00Z', text, result: 'parsed' }];
  const now = new Date('2026-11-26T12:00:00+09:00');
  const lost = checkHealth({ smsRecords: [] }, inbox, now);
  assert.deepEqual(lost.lostSms, [{ date: '2026-11-23', time: '12:19', amount: 4900 }]);
  const ok = checkHealth({ smsRecords: [{ date: '2026-11-23', time: '12:19', amount: 4900, merchant: '배스킨라빈스', kind: 'card' }] }, inbox, now);
  assert.deepEqual(ok.issues, []);
  const odd = checkHealth({ smsRecords: [{ date: '2026-11-23', time: '12:19', amount: 4900, merchant: '김*섭', kind: 'card' }] }, inbox, now);
  assert.deepEqual(odd.issues, ['가게 이름을 못 읽은 문자 1건']);
});

test('수집함 다시 읽기: 해외결제 문자도 가게 이름을 돌려준다(환율 없이, estimated + 외화 금액으로 맞춤)', () => {
  const inbox = [{ id: 'f', receivedAt: '2026-11-24T12:31:00Z', text: '[Web발신]\n현대 네이버 해외승인\n김*섭\n11/24 21:31\nUSD 18.55\nRAILWAY', result: 'parsed' }];
  const { parsed } = recoverFromInbox(inbox);
  assert.deepEqual(parsed.map((p) => [p.date, p.time, p.merchant, p.estimated, p.foreignAmount]), [['2026-11-24', '21:31', 'RAILWAY', true, 18.55]]);
});
