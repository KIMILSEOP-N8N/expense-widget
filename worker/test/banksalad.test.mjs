import { test } from 'node:test';
import assert from 'node:assert/strict';
import { normalizeBanksaladRows, parseBanksaladRange, parseBanksaladExportedAt } from '../src/banksalad.js';
import { buildSummary } from '../src/aggregate.js';

// 엑셀 일련번호: 46266 = 2026-09-01, 시간 0.75 = 18:00
const row = (over) => ({ 날짜: 46266, 시간: 0.75, 타입: '지출', 대분류: '식비', 소분류: '한식', 내용: '김밥천국', 금액: -8000, 화폐: 'KRW', 결제수단: '네이버 현대카드', ...over });

test('지출 행을 공통 레코드로 바꾼다 (날짜·시간 변환, 금액 부호 반전)', () => {
  const { records } = normalizeBanksaladRows([row()]);
  assert.deepEqual(records[0], {
    date: '2026-09-01', time: '18:00', amount: 8000, merchant: '김밥천국',
    source: '네이버 현대카드', kind: 'card', installment: 0, category: '식비',
  });
});

test('이체 행은 버린다 (페이 충전·본인 이체 중복 방지)', () => {
  const { records, skipped } = normalizeBanksaladRows([row({ 타입: '이체', 금액: 50000, 내용: '포인트 충전' })]);
  assert.equal(records.length, 0);
  assert.equal(skipped.transfer, 1);
});

test('페이코로 결제한 대웅제약점(구내식당)은 빼고, 페이코 무신사는 남긴다', () => {
  const { records, skipped } = normalizeBanksaladRows([
    row({ 결제수단: '페이코 간편결제', 내용: '샐러드박스(대웅제약점)(오더)', 금액: -10300 }),
    row({ 결제수단: '페이코 간편결제', 내용: '무신사_CLO1', 금액: -50660, 대분류: '패션/쇼핑' }),
  ]);
  assert.equal(skipped.excluded, 1);
  assert.deepEqual(records.map((r) => r.merchant), ['무신사_CLO1']);
});

test('계좌에서 내 지갑으로 충전한 지출(페이 충전·트래블월렛)은 빼고, 하이패스 충전·카드로 산 충전은 남긴다 (2026-09-27 7월 659만원)', () => {
  const { records, skipped } = normalizeBanksaladRows([
    row({ 결제수단: 'KB종합통장-저축예금', 내용: '토스페이충전', 대분류: '간편결제', 금액: -50000 }),
    row({ 결제수단: 'KB종합통장-저축예금', 내용: '트래블월렛', 대분류: '금융', 금액: -918840 }),
    row({ 결제수단: 'KB종합통장-저축예금', 내용: '카카오페이 충전', 대분류: '간편결제', 금액: -30000 }),
    row({ 결제수단: 'KB종합통장-저축예금', 내용: '티머니', 대분류: '교통', 금액: -55000 }),
    row({ 결제수단: 'KB종합통장-저축예금', 내용: '하이패스충전', 대분류: '교통', 금액: -50000 }),
    row({ 결제수단: '네이버 현대카드', 내용: '스타벅스_충전', 대분류: '카페/간식', 금액: -10000 }),
  ]);
  assert.equal(skipped.charge, 3);
  assert.deepEqual(records.map((r) => r.merchant), ['티머니', '하이패스충전', '스타벅스_충전']);
});

test('페이코가 아닌 결제수단의 대웅제약점은 제외하지 않는다', () => {
  const { records } = normalizeBanksaladRows([row({ 결제수단: '네이버 현대카드', 내용: '쇼부라멘(대웅제약점)' })]);
  assert.equal(records.length, 1);
});

test('네이버페이 포인트 결제는 지출로 센다', () => {
  const { records } = normalizeBanksaladRows([row({ 결제수단: '네이버페이 간편결제(포인트)', 금액: -2000 })]);
  assert.equal(records[0].amount, 2000);
  assert.equal(records[0].kind, 'pay');
});

test('취소(양수 금액)는 음수 레코드가 되어 합계에서 빠진다', () => {
  const { records } = normalizeBanksaladRows([row({ 금액: 3000 })]);
  assert.equal(records[0].amount, -3000);
});

test('결제수단으로 card/bank/pay를 구분한다', () => {
  const { records } = normalizeBanksaladRows([
    row({ 결제수단: '(신) 쿠팡 와우 카드' }),
    row({ 결제수단: 'KB종합통장-저축예금', 내용: '월세' }),
    row({ 결제수단: '카카오페이 간편결제', 내용: 'X' }),
  ]);
  assert.deepEqual(records.map((r) => r.kind), ['card', 'bank', 'pay']);
});

test('우리 규칙이 기타면 뱅크샐러드 대분류로 대신한다 (겹치는 이름은 맞춤)', () => {
  const { records } = normalizeBanksaladRows([
    row({ 내용: '알수없는가게A', 대분류: '카페/간식' }),
    row({ 내용: '알수없는가게B', 대분류: '뷰티/미용' }),
    row({ 내용: '스타벅스 강남', 대분류: '식비' }),
  ]);
  assert.deepEqual(records.map((r) => r.category), ['카페', '뷰티/미용', '카페']);
});

test('전각 문자 내용은 반각으로 정규화한다', () => {
  const { records } = normalizeBanksaladRows([row({ 내용: 'ＳＫ텔레콤' })]);
  assert.equal(records[0].merchant, 'SK텔레콤');
});

test('외화·금액 0·날짜 불량 행은 건너뛴다', () => {
  const { records, skipped } = normalizeBanksaladRows([
    row({ 화폐: 'USD' }), row({ 금액: 0 }), row({ 날짜: '' }),
  ]);
  assert.equal(records.length, 0);
  assert.deepEqual(skipped, { transfer: 0, excluded: 0, charge: 0, foreignCurrency: 1, invalid: 2 });
});

test('문자열 날짜·시간도 받는다', () => {
  const { records } = normalizeBanksaladRows([row({ 날짜: '2026-09-02', 시간: '09:05:30' })]);
  assert.equal(records[0].date, '2026-09-02');
  assert.equal(records[0].time, '09:05');
});

test('뱅크샐러드식 가게 이름으로도 고정비가 잡힌다 (에스케이텔레콤·컬리(멤버스))', () => {
  const { records } = normalizeBanksaladRows([
    row({ 날짜: 46279, 결제수단: '카카오페이 간편결제', 내용: '에스케이텔레콤 (주)', 금액: -69000 }),
    row({ 날짜: 46280, 결제수단: 'KB종합통장-저축예금', 내용: 'SK텔레콤', 금액: -23100 }),
    row({ 날짜: 46282, 결제수단: '네이버페이 간편결제', 내용: '컬리(멤버스)', 금액: -1900 }),
    row({ 날짜: 46276, 결제수단: '네이버페이 간편결제', 내용: '컬리', 금액: -53361 }),
  ]);
  const s = buildSummary(records, { now: new Date('2026-09-24T12:00:00+09:00') });
  const f = Object.fromEntries(s.fixedExpenses.map((x) => [x.name, x]));
  assert.equal(f['핸드폰 요금 (카카오페이)'].amount, 69000);
  assert.equal(f['핸드폰 요금 (카카오페이)'].status, 'paid');
  assert.equal(f['통신비'].amount, 23100);
  assert.equal(f['컬리멤버십'].amount, 1900);
  assert.equal(records.find((r) => r.merchant === '컬리(멤버스)').category, '구독/디지털');
});

test('파일명에서 조회 기간, 메일 제목에서 내보낸 시각을 읽는다', () => {
  assert.deepEqual(parseBanksaladRange('김일섭님_2026-09-01~2026-09-24.zip'), { start: '2026-09-01', end: '2026-09-24' });
  assert.equal(parseBanksaladRange('other.zip'), null);
  assert.equal(parseBanksaladExportedAt('김일섭님의 뱅크샐러드 엑셀 내보내기 데이터 (2026-09-24 19:29:24)'), '2026-09-24T19:29:24+09:00');
});

test('PG 이름만 찍힌 결제의 뱅크샐러드 대분류 중 금융·간편결제는 기타로, 쇼핑 같은 건 그대로', () => {
  const { records } = normalizeBanksaladRows([
    row({ 결제수단: '네이버페이 간편결제', 내용: 'NHNKCP', 대분류: '금융', 금액: -5000 }),
    row({ 결제수단: '네이버페이 간편결제', 내용: 'KCP_결제', 대분류: '쇼핑', 금액: 75000 }),
    row({ 결제수단: '네이버 현대카드', 내용: '카드 연회비', 대분류: '금융', 금액: -10000 }),
  ]);
  assert.deepEqual(records.map((r) => r.category), ['기타', '쇼핑', '금융']);
  assert.equal(records[1].amount, -75000, '환불은 음수');
});

test('들어온 돈(수입·이체)은 deposits로 모으고, 충전·내 계좌 이체·자산 등록은 이유를 붙인다 (2026-09 실제 파일 모양)', () => {
  const { records, deposits, skipped } = normalizeBanksaladRows([
    row({ 타입: '수입', 대분류: '기타수입', 내용: '이지은', 금액: 23500, 결제수단: '입출금통장' }),
    row({ 타입: '이체', 대분류: '현금', 소분류: '미분류', 내용: '허민', 금액: 50000, 결제수단: 'KB종합통장-저축예금' }),
    // 친구가 카카오페이로 보낸 돈
    row({ 타입: '이체', 대분류: '이체', 소분류: '미분류', 내용: '이*규', 금액: 75000, 결제수단: '카카오페이 머니' }),
    // 계좌→카카오페이 충전의 페이 쪽, 내 계좌끼리
    row({ 타입: '이체', 대분류: '내계좌이체', 소분류: '미분류', 내용: '김*섭', 금액: 64290, 결제수단: '카카오페이 머니' }),
    row({ 타입: '이체', 대분류: '내계좌이체', 소분류: '미분류', 내용: '김일섭', 금액: 100000, 결제수단: 'KB종합통장-저축예금' }),
    row({ 타입: '이체', 대분류: '내계좌이체', 소분류: '미분류', 내용: '충전 내역', 금액: 20000, 결제수단: '네이버페이 머니' }),
    row({ 타입: '이체', 대분류: '미분류', 소분류: '미분류', 내용: '포인트 충전', 금액: 50000, 결제수단: '페이코포인트' }),
    row({ 타입: '이체', 대분류: '미분류', 소분류: '미분류', 내용: '자산 추가', 금액: 10000000, 결제수단: '보증금' }),
    row({ 타입: '이체', 대분류: '이체', 내용: '카카오페이', 금액: -50000, 결제수단: 'KB종합통장-저축예금' }),
  ]);
  assert.equal(records.length, 0);
  assert.equal(skipped.transfer, 9);
  assert.deepEqual(deposits.map((d) => [d.merchant, d.amount, d.excludeReason ?? null]), [
    ['이지은', 23500, null], ['허민', 50000, null], ['이*규', 75000, null],
    ['김*섭', 64290, '충전'], ['김일섭', 100000, '내 계좌끼리'], ['충전 내역', 20000, '충전'],
    ['포인트 충전', 50000, '충전'], ['자산 추가', 10000000, '자산 등록'],
  ]);
});

test('계좌에서 고정비 받는 곳으로 보낸 "이체"(관리비·월세)는 지출로 세고, 내 계좌끼리·카드대금·다른 이체는 그대로 뺀다', () => {
  const { records, skipped } = normalizeBanksaladRows([
    row({ 타입: '이체', 대분류: '이체', 내용: '유탑트윈팰리스입주자', 금액: -111400, 결제수단: 'KB종합통장-저축예금' }),
    row({ 타입: '이체', 대분류: '내계좌이체', 내용: '유탑트윈팰리스입주자', 금액: -5000, 결제수단: 'KB종합통장-저축예금' }),
    row({ 타입: '이체', 대분류: '카드대금', 내용: '현대카드대금', 금액: -1660803, 결제수단: 'KB종합통장-저축예금' }),
    row({ 타입: '이체', 대분류: '이체', 내용: '홍길동', 금액: -500000, 결제수단: 'KB종합통장-저축예금' }),
    row({ 타입: '이체', 대분류: '이체', 내용: '유탑트윈팰리스입주자', 금액: -111400, 결제수단: '네이버 현대카드' }),
  ]);
  assert.deepEqual(records.map((r) => [r.merchant, r.amount, r.kind, r.category]), [['유탑트윈팰리스입주자', 111400, 'bank', '주거/공과금']]);
  assert.equal(skipped.transfer, 4);
});

test('같은 집주인에게 보낸 큰돈(보증금 900만원)은 월세로 세지 않고, 매달 60만원은 센다', async () => {
  const { FIXED_EXPENSES } = await import('../src/categories.js');
  const landlord = FIXED_EXPENSES.find((f) => f.name === '월세').keywords[0];
  const { records, transfersOut } = normalizeBanksaladRows([
    row({ 타입: '이체', 대분류: '이체', 내용: landlord, 금액: -9000000, 결제수단: 'KB종합통장-저축예금' }),
    row({ 타입: '이체', 대분류: '이체', 내용: landlord, 금액: -600000, 결제수단: 'KB종합통장-저축예금' }),
  ]);
  assert.deepEqual(records.map((r) => r.amount), [600000]);
  assert.deepEqual(transfersOut.map((t) => t.amount), [9000000]);
});
