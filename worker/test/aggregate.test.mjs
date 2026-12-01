import test from 'node:test';
import assert from 'node:assert/strict';

import { parseDate, parseTime } from '../src/normalize.js';
import { categorize } from '../src/categories.js';
import { buildSummary, budgetConfigFromApp, budgetFor, currentMonthRange, kstParts, previousMonthRange, WIDGET_EXCLUDE_CATEGORIES } from '../src/aggregate.js';

// 2026-08-26 14:30 KST == 2026-08-26 05:30 UTC
const NOW = new Date('2026-08-26T05:30:00Z');

test('parseDate: 여러 표기를 YYYY-MM-DD로', () => {
  assert.equal(parseDate('20260826'), '2026-08-26');
  assert.equal(parseDate('2026-08-26'), '2026-08-26');
  assert.equal(parseDate('2026.08.26'), '2026-08-26');
  assert.equal(parseDate('202608'), '');
  assert.equal(parseDate('20261326'), '', '13월은 거부');
});

test('parseTime: HHMM / HH:MM:SS', () => {
  assert.equal(parseTime('1231'), '12:31');
  assert.equal(parseTime('12:31:00'), '12:31');
  assert.equal(parseTime('931'), '09:31');
  assert.equal(parseTime('9999'), '');
});

test('kstParts: UTC를 KST 날짜로 올바르게 넘김', () => {
  // 2026-08-25 15:00 UTC == 2026-08-26 00:00 KST → 날짜가 넘어가야 함
  assert.equal(kstParts(new Date('2026-08-25T15:00:00Z')).ymd, '2026-08-26');
  assert.equal(kstParts(new Date('2026-08-25T14:59:00Z')).ymd, '2026-08-25');
});

test('currentMonthRange: 1일부터 오늘까지', () => {
  const r = currentMonthRange(NOW);
  assert.equal(r.startDate, '20260801');
  assert.equal(r.endDate, '20260826');
  assert.equal(r.startYmd, '2026-08-01');
  assert.equal(r.endYmd, '2026-08-26');
  assert.equal(r.daysElapsed, 26);
  assert.equal(r.daysInMonth, 31);
});

test('currentMonthRange: 2월 윤년 처리', () => {
  const r = currentMonthRange(new Date('2028-02-10T05:00:00Z'));
  assert.equal(r.daysInMonth, 29, '2028년은 윤년');
});

test('categorize: 좁은 규칙이 넓은 규칙보다 먼저', () => {
  assert.equal(categorize('스타벅스 강남점'), '카페');
  assert.equal(categorize('GS25 역삼점'), '편의점');
  assert.equal(categorize('배달의민족'), '배달');
  assert.equal(categorize('김밥천국'), '식비');
  assert.equal(categorize('이마트 성수점'), '마트/장보기');
  assert.equal(categorize('NETFLIX.COM'), '구독/디지털');
  assert.equal(categorize('알수없는가게123'), '기타');
  assert.equal(categorize(''), '기타');
});

test('buildSummary: 총액·일평균·카테고리·일별', () => {
  const records = [
    { date: '2026-08-01', time: '10:00', amount: 10000, merchant: '스타벅스', source: '신한카드', kind: 'card' },
    { date: '2026-08-01', time: '12:00', amount: 20000, merchant: '김밥천국', source: '신한카드', kind: 'card' },
    { date: '2026-08-26', time: '09:00', amount: 5000, merchant: 'GS25', source: '신한카드', kind: 'card' },
    { date: '2026-08-10', time: '14:00', amount: 500000, merchant: '월세', source: 'KB국민', kind: 'bank' },
  ];
  const s = buildSummary(records, { now: NOW, budget: 1000000 });

  assert.equal(s.total, 535000);
  assert.equal(s.cardTotal, 35000);
  assert.equal(s.bankTotal, 500000);
  assert.equal(s.todayTotal, 5000);
  assert.equal(s.transactionCount, 4);
  assert.equal(s.dailyAverage, Math.round(535000 / 26));
  assert.equal(s.budgetRemaining, 465000);
  assert.equal(s.byDay.length, 26, '1일부터 26일까지 모든 날이 채워짐');
  assert.equal(s.byDay[0].amount, 30000);
  assert.equal(s.byDay[1].amount, 0, '지출 없는 날은 0');
  assert.equal(s.byCategory[0].name, '주거/공과금');
  assert.equal(s.recent[0].merchant, 'GS25', '최신순 정렬');
  assert.equal(s.widgetTotal, 35000, '위젯 총액은 주거/공과금(월세 50만) 뺀 값');
});

test('buildSummary: widgetTotal — 제외 카테고리가 없으면 total과 같다', () => {
  const s = buildSummary([
    { date: '2026-08-05', time: '10:00', amount: 3000, merchant: '스타벅스', source: 'A', kind: 'card' },
  ], { now: NOW });
  assert.equal(s.widgetTotal, s.total);
});

test('buildSummary: widgetTotal — 제외 목록 전체가 지출이어도 음수로 안 내려감', () => {
  const s = buildSummary([
    { date: '2026-08-05', time: '10:00', amount: 500000, merchant: '월세', source: 'A', kind: 'bank' },
  ], { now: NOW });
  assert.equal(s.total, 500000);
  assert.equal(s.widgetTotal, 0);
  assert.equal(WIDGET_EXCLUDE_CATEGORIES.includes('주거/공과금'), true);
});

test('buildSummary: 이번 달 밖의 건은 제외', () => {
  const s = buildSummary([
    { date: '2026-07-31', time: '10:00', amount: 99999, merchant: '지난달', source: 'A', kind: 'card' },
    { date: '2026-08-05', time: '10:00', amount: 1000, merchant: '이번달', source: 'A', kind: 'card' },
  ], { now: NOW });
  assert.equal(s.total, 1000);
});

test('buildSummary: 완전히 같은 문자는 한 건으로, 뱅크샐러드의 같은 줄 두 개는 두 번 결제로 (2026-11-26)', () => {
  const dup = { date: '2026-08-05', time: '10:00', amount: 1000, merchant: '중복', source: 'A', kind: 'card' };
  const sms = buildSummary([{ ...dup, origin: 'sms' }, { ...dup, origin: 'sms' }], { now: NOW });
  assert.equal(sms.total, 1000);
  assert.equal(sms.transactionCount, 1);
  const bs = buildSummary([dup, { ...dup }], { now: NOW });
  assert.equal(bs.total, 2000);
  assert.equal(bs.transactionCount, 2);
});

test('buildSummary: transactions는 이번 달 전체(최신순), recent는 그 앞 20건', () => {
  const records = Array.from({ length: 25 }, (_, i) => ({
    date: `2026-08-${String(1 + i).padStart(2, '0')}`, time: '12:00', amount: 1000 + i, merchant: `가게${i}`, source: 'A', kind: 'card',
  }));
  records.push({ date: '2026-07-31', time: '10:00', amount: 5, merchant: '지난달', source: 'A', kind: 'card' });
  const s = buildSummary(records, { now: NOW });
  assert.equal(s.transactions.length, 25, '지난달 건은 빠지고 이번 달 25건 전부');
  assert.equal(s.transactions[0].date, '2026-08-25', '최신순');
  assert.equal(s.recent.length, 20);
  assert.deepEqual(s.recent, s.transactions.slice(0, 20));
  const byDaySum = s.byDay.reduce((t, d) => t + d.amount, 0);
  assert.equal(s.transactions.reduce((t, r) => t + r.amount, 0), byDaySum, '날짜별 합과 전체 내역 합이 같다');
});

test('buildSummary: 빈 입력에도 안전', () => {
  const s = buildSummary([], { now: NOW });
  assert.equal(s.total, 0);
  assert.equal(s.dailyAverage, 0);
  assert.equal(s.byDay.length, 26);
  assert.deepEqual(s.byCategory, []);
});

test('categorize: PG 이름은 떼고 분류한다 (토스페이먼츠가 간편결제 키워드에 안 걸림, 이니시스_애플스토어는 쇼핑)', () => {
  assert.equal(categorize('토스페이먼츠 주식회사'), '기타');
  assert.equal(categorize('NHNKCP'), '기타');
  assert.equal(categorize('이니시스_애플스토어'), '쇼핑');
  assert.equal(categorize('카카오페이'), '간편결제', '계좌 적요의 간편결제는 그대로');
  assert.equal(categorize('송금 내역'), '이체/송금');
});

test('categorize: IoT 요금은 이체/송금이 아니라 통신', () => {
  assert.equal(categorize('ktIOT자동이체'), '통신');
});

test('budgetFor: budgetMonth가 있으면 그 달(KST)에만 예산을 적용한다', () => {
  const cfg = { budget: '1500000', budgetMonth: '2026-09' };
  assert.equal(budgetFor(cfg, new Date('2026-09-25T03:00:00Z')), 1500000);
  assert.equal(budgetFor(cfg, new Date('2026-09-30T15:30:00Z')), 0, 'UTC로는 9/30이지만 KST로는 10/1');
  assert.equal(budgetFor(cfg, new Date('2026-08-31T14:59:00Z')), 0);
  assert.equal(budgetFor({ budget: 1800000 }, new Date('2026-10-05T03:00:00Z')), 1800000, 'budgetMonth 없으면 매달');
  assert.equal(budgetFor({ budget: '0', budgetMonth: '' }), 0);
  assert.equal(budgetFor(), 0);
});

test('budgetConfigFromApp: 보낸 달(KST)에만 적용되고 다음 달 1일에 자동으로 0이 된다', () => {
  const setAt = new Date('2026-09-30T14:30:00Z'); // KST 9/30 23:30
  const cfg = budgetConfigFromApp(1500000, setAt);
  assert.deepEqual(cfg, { budget: 1500000, budgetMonth: '2026-09', setAt: '2026-09-30T14:30:00.000Z', source: 'app' });
  assert.equal(budgetFor(cfg, new Date('2026-09-30T14:59:00Z')), 1500000, 'KST 9/30 23:59까지는 적용');
  assert.equal(budgetFor(cfg, new Date('2026-09-30T15:00:00Z')), 0, 'KST 10/1 0시부터 초기화');
  assert.equal(budgetConfigFromApp(1500000, new Date('2026-09-30T15:30:00Z')).budgetMonth, '2026-10', 'UTC 9/30이어도 KST 10/1이면 10월 예산');
});

test('budgetConfigFromApp: 0은 예산 없음, 쉼표·원이 붙은 문자열도 받는다', () => {
  const now = new Date('2026-09-25T03:00:00Z');
  assert.equal(budgetConfigFromApp(0, now).budget, 0);
  assert.equal(budgetFor(budgetConfigFromApp(0, now), now), 0);
  assert.equal(budgetConfigFromApp('1,500,000원', now).budget, 1500000);
  assert.equal(budgetConfigFromApp(' 2000000 ', now).budget, 2000000);
  assert.equal(budgetConfigFromApp(100000000, now).budget, 100000000, '1억까지');
});

test('budgetConfigFromApp: 음수·소수·1억 초과·빈 값·숫자 아님은 거절한다', () => {
  const now = new Date('2026-09-25T03:00:00Z');
  for (const bad of [-1, 1.5, 100000001, '', '   ', null, undefined, 'abc', true, {}, [], NaN, Infinity]) {
    assert.ok(budgetConfigFromApp(bad, now).error, `거절해야 함: ${JSON.stringify(bad)}`);
  }
});

test('previousMonthRange: 1월이면 작년 12월', () => {
  assert.deepEqual(previousMonthRange(new Date('2026-09-25T03:00:00Z')), { startYmd: '2026-08-01', endYmd: '2026-08-31' });
  assert.deepEqual(previousMonthRange(new Date('2027-01-10T03:00:00Z')), { startYmd: '2026-12-01', endYmd: '2026-12-31' });
});

test('고정비: 아직 안 나간 항목의 예상 금액은 지난달 실제 결제액, 없으면 기본값', () => {
  const now = new Date('2026-10-05T03:00:00Z');
  const rec = (date, merchant, amount) => ({ date, time: '10:00', amount, merchant, source: '카드', kind: 'card' });
  const s = buildSummary([rec('2026-09-24', 'RAILWAY', 30189), rec('2026-09-02', '컬리(멤버스)', 1900)], { now });
  const f = Object.fromEntries(s.fixedExpenses.map((x) => [x.name, x]));
  assert.equal(f['Railway 호스팅'].status, 'pending');
  assert.equal(f['Railway 호스팅'].amount, 30189);
  assert.equal(f['Railway 호스팅'].expectedFrom, 'lastMonth');
  assert.equal(f['Railway 호스팅'].isEstimated, true);
  assert.equal(f['관리비'].amount, 115000, '지난달 기록이 없으면 FIXED_EXPENSES의 기본값');
  assert.equal(f['관리비'].expectedFrom, 'preset');
  assert.equal(s.total, 0, '지난달 기록은 이번 달 합계에 안 들어간다');
});

test('고정비: 취소·환불(음수)은 "완료"로 보지 않는다', () => {
  const now = new Date('2026-09-25T03:00:00Z');
  const s = buildSummary([{ date: '2026-09-10', time: '10:00', amount: -7890, merchant: '쿠팡(와우 멤버십)', source: '카드', kind: 'card' }], { now });
  const wow = s.fixedExpenses.find((x) => x.name === '쿠팡 와우 멤버십');
  assert.equal(wow.status, 'pending');
});

test('이달 예상: 고정비는 한 번만, 나머지 생활비만 지금 속도로 한 달치 + 아직 안 나간 고정비 예상액', () => {
  const now = new Date('2026-09-03T12:00:00+09:00'); // 3일째, 30일짜리 달
  const r = (over) => ({ date: '2026-09-02', time: '12:00', amount: 10000, merchant: '김밥천국', source: '현대카드', kind: 'card', installment: 0, ...over });
  const s = buildSummary([
    r({ merchant: '윤옥철', amount: 600000, date: '2026-09-03' }), // 월세(고정비) — 월초에 나감
    r({ amount: 30000 }),
  ], { now });
  const fixedTotal = s.fixedExpensesTotal;
  // 생활비 30,000 ÷ 3일 × 30일 = 300,000 + 고정비 전체(월세 실제 + 나머지 예상)
  assert.equal(s.projectedMonth, 300000 + fixedTotal);
  // 예전 방식(630,000 ÷ 3 × 30 = 6,300,000)처럼 월세를 30번 세지 않는다
  assert.ok(s.projectedMonth < 2000000);
});

test('카테고리: 배스킨라빈스는 카페, 헨지스에너지는 주유, 아이파킹·성동구도시관리공단(주차)은 교통 (2026-11-26)', async () => {
  const { categorize } = await import('../src/categories.js');
  assert.deepEqual(
    ['배스킨라빈스파르나스몰', '베스킨라빈스31옥수역점', '헨지스에너지직영해동', '아이파킹주식회사', '성동구도시관리공단'].map(categorize),
    ['카페', '카페', '주유', '교통', '교통'],
  );
});

test('categorize: 이름이 정확히 같을 때만 쓰는 분류(대웅제약 매점·나이스_머니포인트 커피) — 비슷한 이름은 안 삼킨다', () => {
  assert.equal(categorize('대웅제약'), '편의점');
  assert.equal(categorize('대웅제약 '), '편의점');
  assert.equal(categorize('나이스_머니포인트'), '카페');
  assert.equal(categorize('투썸플레이스대웅제약사옥점'), '카페');
  assert.notEqual(categorize('대웅제약점'), '편의점');
});
