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
