// CODEF 시절 단위 테스트 — 2026-09-24 CODEF 중단 후 worker/test/aggregate.test.mjs에서 분리해 보관.
// 같은 폴더 구조의 ../src/normalize.js·codef.js(보관본)를 대상으로 한다.
import test from 'node:test';
import assert from 'node:assert/strict';

import { parseAmount, normalizeCardRows, normalizeBankRows } from '../src/normalize.js';
import { decodeCodefBody, toRows } from '../src/codef.js';

test('parseAmount: 콤마·원 표기·음수', () => {
  assert.equal(parseAmount('1,234'), 1234);
  assert.equal(parseAmount('12,345원'), 12345);
  assert.equal(parseAmount('-500'), -500);
  assert.equal(parseAmount(''), 0);
  assert.equal(parseAmount(null), 0);
  assert.equal(parseAmount('abc'), 0);
});

test('normalizeCardRows: 취소 건과 0원은 제외', () => {
  const rows = [
    { resUsedDate: '20260810', resUsedTime: '123100', resUsedAmount: '5,600', resMemberStoreName: '스타벅스 강남점', resCancelYN: 'N' },
    { resUsedDate: '20260811', resUsedTime: '090000', resUsedAmount: '30000', resMemberStoreName: '취소된가게', resCancelYN: 'Y' },
    { resUsedDate: '20260812', resUsedTime: '090000', resUsedAmount: '0', resMemberStoreName: '0원' },
    { resUsedDate: '', resUsedAmount: '1000', resMemberStoreName: '날짜없음' },
  ];
  const out = normalizeCardRows(rows, '신한카드');
  assert.equal(out.length, 1);
  assert.deepEqual(out[0], {
    date: '2026-08-10', time: '12:31', amount: 5600,
    merchant: '스타벅스 강남점', source: '신한카드', kind: 'card', installment: 0,
  });
});

test('normalizeCardRows: resCancelYN 코드값 0/1/2/3 (CODEF 개발가이드 실제 규격)', () => {
  const rows = [
    // "0" 정상 → 그대로 지출
    { resUsedDate: '20260810', resUsedTime: '120000', resUsedAmount: '10000', resMemberStoreName: '정상', resCancelYN: '0' },
    // "1" 전체취소 → 제외
    { resUsedDate: '20260811', resUsedTime: '120000', resUsedAmount: '20000', resMemberStoreName: '전체취소', resCancelYN: '1' },
    // "3" 승인거절 → 돈이 안 나갔으므로 제외 (예전 코드는 이걸 지출로 셌다)
    { resUsedDate: '20260812', resUsedTime: '120000', resUsedAmount: '99000', resMemberStoreName: '거절', resCancelYN: '3' },
    // "2" 부분취소 → 이용금액 - 취소금액 만 지출
    { resUsedDate: '20260813', resUsedTime: '120000', resUsedAmount: '50000', resCancelAmount: '20000', resMemberStoreName: '부분취소', resCancelYN: '2' },
    // "2" 인데 취소금액을 안 주는 기관 → 원금 유지 (누락보다 과대계상이 낫다)
    { resUsedDate: '20260814', resUsedTime: '120000', resUsedAmount: '7000', resCancelAmount: '', resMemberStoreName: '부분취소_금액없음', resCancelYN: '2' },
    // 부분취소인데 전액이 취소된 셈 → 0원이라 제외
    { resUsedDate: '20260815', resUsedTime: '120000', resUsedAmount: '3000', resCancelAmount: '3000', resMemberStoreName: '전액차감', resCancelYN: '2' },
  ];
  const out = normalizeCardRows(rows, 'KB카드');
  assert.deepEqual(
    out.map((r) => [r.merchant, r.amount]),
    [['정상', 10000], ['부분취소', 30000], ['부분취소_금액없음', 7000]],
  );
});

test('normalizeCardRows: 대체 필드명도 인식', () => {
  const out = normalizeCardRows([
    { resApprovalDate: '20260805', resApprovalAmount: '12000', resStoreName: '김밥천국' },
  ], '국민카드');
  assert.equal(out.length, 1);
  assert.equal(out[0].amount, 12000);
  assert.equal(out[0].merchant, '김밥천국');
});

test('normalizeBankRows: 출금만, 입금은 버림', () => {
  const rows = [
    { resAccountTrDate: '20260803', resAccountTrTime: '141000', resAccountOut: '50000', resAccountIn: '0', resAccountDesc3: '월세' },
    { resAccountTrDate: '20260804', resAccountOut: '0', resAccountIn: '3000000', resAccountDesc3: '급여' },
  ];
  const out = normalizeBankRows(rows, 'KB국민');
  assert.equal(out.length, 1);
  assert.equal(out[0].merchant, '월세');
  assert.equal(out[0].amount, 50000);
});

test('normalizeBankRows: 카드대금 출금은 중복이라 제외', () => {
  const rows = [
    { resAccountTrDate: '20260815', resAccountOut: '800000', resAccountDesc3: '신한카드결제' },
    { resAccountTrDate: '20260815', resAccountOut: '50000', resAccountDesc3: '월세' },
  ];
  const out = normalizeBankRows(rows, 'KB국민', { excludePatterns: ['카드'] });
  assert.equal(out.length, 1);
  assert.equal(out[0].merchant, '월세');
});

test('decodeCodefBody: URL 인코딩된 한글 응답 복원', () => {
  const original = { result: { code: 'CF-00000', message: '성공' }, data: [{ resMemberStoreName: '스타벅스 강남점' }] };
  const encoded = encodeURIComponent(JSON.stringify(original));
  assert.deepEqual(decodeCodefBody(encoded), original);
  // 평문 JSON도 통과해야 함
  assert.deepEqual(decodeCodefBody(JSON.stringify(original)), original);
});

test('toRows: 배열/래핑된 객체 모두 평탄화', () => {
  assert.equal(toRows([1, 2]).length, 2);
  assert.equal(toRows({ resTrHistoryList: [1, 2, 3] }).length, 3);
  assert.equal(toRows({ somethingElse: [1] }).length, 1);
  assert.equal(toRows(null).length, 0);
});

test('toRows: 결과 1건일 때 배열 없이 레코드 객체만 오는 경우 (sandbox approval-list 실측)', () => {
  const single = { resUsedDate: '20260826', resUsedAmount: '10000', resMemberStoreName: '테스트' };
  const rows = toRows(single);
  assert.equal(rows.length, 1);
  assert.equal(rows[0].resMemberStoreName, '테스트');
  // res* 필드가 없는 객체(예: 요약/메타 정보)는 여전히 빈 배열
  assert.equal(toRows({ foo: 'bar' }).length, 0);
});
