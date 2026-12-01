import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildSummary } from '../src/aggregate.js';
import { buildPlan } from '../src/plan.js';

// 지난 달 하나: 토요일엔 카페·쇼핑, 화요일엔 카페만. 월세(주거)는 하루 계획에서 빠지고 큰 결제는 예비비로.
const NOV_END = new Date('2026-11-30T23:00:00+09:00');
const tx = (date, amount, merchant, category, time = '12:00') => ({ date, time, amount, merchant, source: '카드', kind: 'card', installment: 0, category });
const novRecords = [];
for (const d of ['07', '14', '21', '28']) { // 토요일
  novRecords.push(tx(`2026-11-${d}`, 30000, '쿠팡', '쇼핑'), tx(`2026-11-${d}`, 5000, '스타벅스', '카페', '15:00'));
}
for (const d of ['03', '10', '17', '24']) novRecords.push(tx(`2026-11-${d}`, 4500, '일커피', '카페')); // 화요일
novRecords.push(tx('2026-11-22', 600000, '집주인', '주거/공과금'), tx('2026-11-15', 300000, '트립닷컴', '여행/숙박'));
const nov = buildSummary(novRecords, { now: NOV_END });

test('계획: 예산 = 고정비 + 큰 지출 예비비 + 하루하루 생활비, 요일 가중치(토 > 화), 습관 항목만', () => {
  const now = new Date('2026-12-01T09:00:00+09:00');
  const dec = buildSummary([], { now, budget: 1000000 });
  const p = buildPlan({ current: dec, history: [{ month: '2026-11', summary: nov }], now });
  assert.equal(p.budget, 1000000);
  assert.equal(p.budgetSuggested, false);
  assert.equal(p.fixedTotal + p.reserve + p.life, p.budget);
  assert.equal(p.days.length, 31);
  const sat = p.days.find((d) => d.date === '2026-12-05');
  const tue = p.days.find((d) => d.date === '2026-12-08');
  assert.ok(sat.planned > tue.planned, `토 ${sat.planned} > 화 ${tue.planned}`);
  assert.deepEqual(sat.items.filter((i) => i.category !== '그 밖 · 여유').map((i) => i.category).sort(), ['쇼핑', '카페']);
  assert.ok(!p.days.some((d) => d.items.some((i) => ['주거/공과금', '여행/숙박'].includes(i.category))), '월세·한 번짜리 여행은 하루 항목에 없다');
  assert.equal(p.days[0].state, 'today');
});

test('계획: 예산이 없으면 최근 달 평균의 90%를 제안, 오늘 초과하면 남은 날을 줄여 다시 나눈다', () => {
  const now = new Date('2026-12-10T21:00:00+09:00');
  const spent = [tx('2026-12-02', 90000, '쿠팡', '쇼핑')];
  const dec = buildSummary(spent, { now });
  const p = buildPlan({ current: dec, history: [{ month: '2026-11', summary: nov }], now });
  assert.equal(p.budgetSuggested, true);
  assert.equal(p.budget, Math.round(nov.total * 0.9 / 10000) * 10000);
  const before = p.days.filter((d) => d.date >= '2026-12-10').reduce((s, d) => s + d.base, 0);
  const after = p.days.filter((d) => d.date >= '2026-12-10').reduce((s, d) => s + d.planned, 0);
  assert.ok(after < before, '이미 많이 쓴 만큼 남은 날 계획이 줄어든다');
  assert.equal(p.days.find((d) => d.date === '2026-12-02').state, 'over');
});

test('계획: 정해 둔 예산에 딱 맞게 — 날짜별 합 = 생활비, 남은 날 합 = 남은 돈, 하루 항목 합 = 그날 계획(원 단위)', () => {
  for (const budget of [1234567, 900000, 2500000]) {
    const now = new Date('2026-12-10T21:00:00+09:00');
    const dec = buildSummary([tx('2026-12-02', 37300, '쿠팡', '쇼핑'), tx('2026-12-05', 150000, '트립닷컴', '여행/숙박')], { now, budget });
    const p = buildPlan({ current: dec, history: [{ month: '2026-11', summary: nov }], now });
    assert.equal(p.budget, budget);
    assert.equal(p.fixedTotal + p.reserve + p.life, budget);
    assert.equal(p.days.reduce((s, d) => s + d.base, 0), p.life);
    assert.equal(p.days.filter((d) => d.date >= '2026-12-10').reduce((s, d) => s + d.planned, 0), p.remaining);
    for (const d of p.days.filter((x) => x.planned > 0)) assert.equal(d.items.reduce((s, i) => s + i.amount, 0), d.planned, d.date);
  }
});

test('계획: 예산이 고정비보다 작으면 숨기지 않고 알린다', () => {
  const now = new Date('2026-12-01T09:00:00+09:00');
  const dec = buildSummary([], { now, budget: 1000, fixedRules: [{ merchant: '집주인', amount: 600000 }] });
  const p = buildPlan({ current: dec, history: [{ month: '2026-11', summary: nov }], now });
  assert.equal(p.life, 0);
  assert.match(p.warnings.join(' '), /고정비/);
});

test('계획: 남은 생활비가 아주 적어도 음수인 날이 없고 합은 정확하다', async () => {
  const { splitExact } = await import('../src/plan.js');
  for (const [total, n] of [[150, 3], [1450, 29], [99, 5], [0, 4], [1000000, 31], [123456, 7]]) {
    const w = Array.from({ length: n }, (_, i) => 0.5 + (i % 7) / 5);
    const parts = splitExact(total, w);
    assert.equal(parts.reduce((s, v) => s + v, 0), total, `${total}/${n}`);
    assert.ok(parts.every((v) => v >= 0), `${total}/${n}: ${parts}`);
  }
});

test('계획: 큰 결제의 환불은 생활비가 아니라 예비비로 돌아간다', () => {
  const now = new Date('2026-12-10T21:00:00+09:00');
  const recs = [tx('2026-12-03', 400000, '가전몰', '쇼핑'), tx('2026-12-06', -400000, '가전몰', '쇼핑'), tx('2026-12-04', 20000, '쿠팡', '쇼핑')];
  const p = buildPlan({ current: buildSummary(recs, { now, budget: 1500000 }), history: [{ month: '2026-11', summary: nov }], now });
  assert.equal(p.reserveUsed, 0, '샀다가 환불한 큰 결제는 예비비를 안 쓴 셈');
  assert.equal(p.spentLife, 20000, '환불이 생활비를 늘리지 않는다');
});

test('계획: 예정일이 지났는데 안 나간 고정비는 오늘 카드에, 하루 생활비 계획·평소 비교', () => {
  const rules = [{ merchant: '넷플릭스', amount: 13500 }];
  const novWithFixed = buildSummary([...novRecords, tx('2026-11-05', 13500, '넷플릭스', '구독')], { now: NOV_END, fixedRules: rules });
  const now = new Date('2026-12-10T21:00:00+09:00');
  const dec = buildSummary([], { now, budget: 1000000, fixedRules: rules });
  const p = buildPlan({ current: dec, history: [{ month: '2026-11', summary: novWithFixed }], now });
  const todayFixed = p.days.find((d) => d.date === '2026-12-10').fixed;
  assert.deepEqual(todayFixed.map((f) => [f.name, f.overdue, f.dueDay]), [['넷플릭스', true, 5]]);
  assert.equal(p.days.find((d) => d.date === '2026-12-05').fixed.length, 0);
  assert.equal(p.daily.plan, Math.round(p.life / 31));
  assert.ok(p.daily.usual > 0);
  assert.equal(p.daily.left, Math.round(p.remaining / 22));
});

test('결제 알림 문구: 오늘 남은 돈·이번 달 남은 생활비, 넘으면 내일부터 하루, 큰 지출은 예비비, 계획 없으면 예산', async () => {
  const { paymentNotice, depositNotice } = await import('../src/plan.js');
  const { summarizeLedger } = await import('../src/merge.js');
  const now = new Date('2026-12-10T12:30:00+09:00');
  const histRecs = novRecords.map((r) => ({ ...r, origin: 'banksalad' }));
  const ledger = (sms) => ({ records: histRecs, smsRecords: sms, coverageStart: '2026-11-01', exportedAt: '2026-12-10T00:00:00Z',
    lastRange: { start: '2026-11-01', end: '2026-11-30' }, coverage: [{ start: '2026-11-01', end: '2026-11-30' }] });
  const pay = (amount, merchant = '일커피') => ({ date: '2026-12-10', time: '12:20', amount, merchant, source: '현대카드', kind: 'card', installment: 0, origin: 'sms' });

  const small = pay(4500);
  const s1 = summarizeLedger(ledger([small]), { budget: 3000000, now });
  assert.ok(s1.plan, '지난 달이 있으면 계획이 붙는다');
  const n1 = paymentNotice(s1, small, now);
  assert.match(n1, /^일커피 4,500원 · 오늘 .+ 남음 · 이번 달 생활비 .+만 남음$/);

  const lots = pay(200000 - 1, '오마카세');
  const s2 = summarizeLedger(ledger([lots]), { budget: 1500000, now });
  const n2 = paymentNotice(s2, lots, now);
  assert.match(n2, s2.plan.bigThreshold <= lots.amount ? /큰 지출/ : /오늘 계획보다 .+ 넘음 · (내일부터 하루|이번 달 생활비)/);

  const big = pay(500000, '가전몰');
  const s3 = summarizeLedger(ledger([big]), { budget: 1500000, now });
  assert.match(paymentNotice(s3, big, now), /^가전몰 500,000원 · 큰 지출/);

  const s4 = { budget: 0, total: 123456, fixedExpenses: [] };
  assert.equal(paymentNotice(s4, small, now), '일커피 4,500원 · 이번 달 12.3만');
  assert.equal(paymentNotice({ ...s4, budget: 1000000, budgetRemaining: 876544 }, pay(-4500), now), '일커피 취소 4,500원 · 이번 달 예산 87.7만 남음');
  assert.equal(depositNotice({ amount: 30000, merchant: '이*규' }), '입금 30,000원 (이*규) · 돌려받은 돈이면 앱 「받은 돈」에서 체크');
});
