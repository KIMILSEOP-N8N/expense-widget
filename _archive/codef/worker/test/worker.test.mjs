/**
 * Worker 통합 테스트.
 * 진짜 CODEF 대신 가짜 서버(fetch 스텁)와 가짜 KV를 붙여서
 * index.js 의 인증 / 조회 / 집계 / 장애 대응 흐름을 검증합니다.
 */
import test from 'node:test';
import assert from 'node:assert/strict';

import worker from '../src/index.js';

const NOW = new Date('2026-08-26T05:30:00Z'); // 2026-08-26 14:30 KST

// ---------- 가짜 KV ----------
function makeKV() {
  const map = new Map();
  return {
    map,
    async get(key, type) {
      const v = map.get(key);
      if (v === undefined) return null;
      return type === 'json' ? JSON.parse(v) : v;
    },
    async put(key, value) {
      map.set(key, value);
    },
  };
}

// ---------- 가짜 CODEF ----------
function codefResponse(data) {
  const payload = { result: { code: 'CF-00000', message: '성공' }, data };
  return new Response(encodeURIComponent(JSON.stringify(payload)), { status: 200 });
}

function installFetchStub({ cardRows = [], bankRows = [], failCard = false } = {}) {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    const href = typeof url === 'string' ? url : url.toString();
    calls.push(href);

    if (href.includes('oauth.codef.io')) {
      return new Response(JSON.stringify({ access_token: 'test-token', expires_in: 86400 }), { status: 200 });
    }
    if (href.includes('approval-list')) {
      if (failCard) {
        return new Response(
          encodeURIComponent(JSON.stringify({ result: { code: 'CF-12100', message: '로그인 실패' } })),
          { status: 200 },
        );
      }
      return codefResponse(cardRows);
    }
    if (href.includes('transaction-list')) {
      return codefResponse({ resTrHistoryList: bankRows });
    }
    throw new Error('예상치 못한 요청: ' + href);
  };
  return calls;
}

function makeEnv(overrides = {}) {
  return {
    EXPENSE_KV: makeKV(),
    CODEF_CLIENT_ID: 'id',
    CODEF_CLIENT_SECRET: 'secret',
    CODEF_ENV: 'product',
    API_TOKEN: 'super-secret-token',
    BUDGET: '1800000',
    ACCOUNTS: JSON.stringify([
      { type: 'card', name: '신한카드', organization: '0301', connectedId: 'cid-1' },
      { type: 'bank', name: 'KB국민', organization: '0004', connectedId: 'cid-2', account: '110123456789' },
    ]),
    ...overrides,
  };
}

const req = (path, token) =>
  new Request('https://w.example.com' + path, {
    headers: token ? { Authorization: `Bearer ${token}` } : {},
  });

const CARD_ROWS = [
  { resUsedDate: '20260805', resUsedTime: '123100', resUsedAmount: '5600', resMemberStoreName: '스타벅스 강남점', resCancelYN: 'N' },
  { resUsedDate: '20260826', resUsedTime: '091200', resUsedAmount: '1550', resMemberStoreName: '서울교통공사', resCancelYN: 'N' },
  { resUsedDate: '20260810', resUsedTime: '200000', resUsedAmount: '30000', resMemberStoreName: '취소건', resCancelYN: 'Y' },
];

const BANK_ROWS = [
  { resAccountTrDate: '20260805', resAccountTrTime: '140000', resAccountOut: '500000', resAccountDesc3: '월세' },
  { resAccountTrDate: '20260815', resAccountOut: '800000', resAccountDesc3: '신한카드결제' }, // 중복이라 제외돼야 함
  { resAccountTrDate: '20260806', resAccountOut: '0', resAccountIn: '3000000', resAccountDesc3: '급여' },
];

test('/health 는 인증 없이 열림', async () => {
  installFetchStub();
  const res = await worker.fetch(req('/health'), makeEnv());
  assert.equal(res.status, 200);
});

test('토큰 없으면 401', async () => {
  installFetchStub();
  const res = await worker.fetch(req('/summary'), makeEnv());
  assert.equal(res.status, 401);
});

test('틀린 토큰이면 401', async () => {
  installFetchStub();
  const res = await worker.fetch(req('/summary', 'wrong-token'), makeEnv());
  assert.equal(res.status, 401);
});

test('/refresh 가 카드+계좌를 합쳐 집계', async () => {
  installFetchStub({ cardRows: CARD_ROWS, bankRows: BANK_ROWS });
  const env = makeEnv();
  const res = await worker.fetch(req('/refresh', 'super-secret-token'), env);
  assert.equal(res.status, 200);

  const body = await res.json();
  // 카드 5600 + 1550, 은행 월세 500000 (카드결제 800000·입금은 제외)
  assert.equal(body.cardTotal, 7150);
  assert.equal(body.bankTotal, 500000);
  assert.equal(body.total, 507150);
  assert.equal(body.transactionCount, 3);
  assert.equal(body.budget, 1800000);
  assert.equal(body.budgetRemaining, 1800000 - 507150);
  assert.equal(body.sourceStatus.length, 2);
  assert.ok(body.sourceStatus.every((s) => s.status === 'ok'));
  assert.ok(body.byDay.length >= 26);
});

test('/refresh 결과가 KV에 저장되고 /summary 는 CODEF를 다시 부르지 않음', async () => {
  const calls = installFetchStub({ cardRows: CARD_ROWS, bankRows: BANK_ROWS });
  const env = makeEnv();

  await worker.fetch(req('/refresh', 'super-secret-token'), env);
  const afterRefresh = calls.length;
  assert.ok(afterRefresh > 0);

  const res = await worker.fetch(req('/summary', 'super-secret-token'), env);
  assert.equal(res.status, 200);
  assert.equal(calls.length, afterRefresh, '/summary 는 네트워크를 타지 않아야 함');

  const body = await res.json();
  assert.equal(body.total, 507150);
});

test('한 기관이 실패해도 나머지는 집계됨', async () => {
  installFetchStub({ cardRows: CARD_ROWS, bankRows: BANK_ROWS, failCard: true });
  const env = makeEnv();
  const res = await worker.fetch(req('/refresh', 'super-secret-token'), env);
  const body = await res.json();

  assert.equal(body.cardTotal, 0);
  assert.equal(body.bankTotal, 500000);
  const card = body.sourceStatus.find((s) => s.name === '신한카드');
  assert.equal(card.status, 'error');
  assert.match(card.error, /CF-12100/);
  assert.equal(body.hasSourceError, true, '일부만 실패해도 위젯이 경고할 수 있어야 함');
});

test('전부 성공하면 hasSourceError 는 false', async () => {
  installFetchStub({ cardRows: CARD_ROWS, bankRows: BANK_ROWS });
  const res = await worker.fetch(req('/refresh', 'super-secret-token'), makeEnv());
  const body = await res.json();
  assert.equal(body.hasSourceError, false);
});

test('전부 실패하면 기존 값을 덮어쓰지 않고 stale 표시', async () => {
  const env = makeEnv({
    ACCOUNTS: JSON.stringify([{ type: 'card', name: '신한카드', organization: '0301', connectedId: 'cid-1' }]),
  });

  installFetchStub({ cardRows: CARD_ROWS });
  const first = await (await worker.fetch(req('/refresh', 'super-secret-token'), env)).json();
  assert.equal(first.total, 7150);

  installFetchStub({ failCard: true });
  const second = await (await worker.fetch(req('/refresh', 'super-secret-token'), env)).json();
  assert.equal(second.total, 7150, '0원으로 깜빡이지 않아야 함');
  assert.equal(second.stale, true);
  assert.equal(second.hasSourceError, true);
});

test('액세스 토큰은 KV에 캐시되어 재발급되지 않음', async () => {
  const calls = installFetchStub({ cardRows: CARD_ROWS });
  const env = makeEnv({
    ACCOUNTS: JSON.stringify([{ type: 'card', name: '신한카드', organization: '0301', connectedId: 'cid-1' }]),
  });

  await worker.fetch(req('/refresh', 'super-secret-token'), env);
  await worker.fetch(req('/refresh', 'super-secret-token'), env);

  const tokenCalls = calls.filter((u) => u.includes('oauth.codef.io'));
  assert.equal(tokenCalls.length, 1, '두 번째 호출은 캐시된 토큰을 써야 함');
});

test('ACCOUNTS 가 비었으면 친절한 오류', async () => {
  installFetchStub();
  const env = makeEnv({ ACCOUNTS: '[]' });
  const res = await worker.fetch(req('/refresh', 'super-secret-token'), env);
  assert.equal(res.status, 500);
  const body = await res.json();
  assert.match(body.error, /ACCOUNTS/);
});

test('ACCOUNTS 가 깨진 JSON이어도 죽지 않음', async () => {
  installFetchStub();
  const env = makeEnv({ ACCOUNTS: '{not json' });
  const res = await worker.fetch(req('/refresh', 'super-secret-token'), env);
  assert.equal(res.status, 500);
  const body = await res.json();
  assert.match(body.error, /JSON/);
});

test('cron(scheduled) 핸들러도 KV를 채움', async () => {
  installFetchStub({ cardRows: CARD_ROWS, bankRows: BANK_ROWS });
  const env = makeEnv();
  const pending = [];
  await worker.scheduled({}, env, { waitUntil: (p) => pending.push(p) });
  await Promise.all(pending);

  const stored = await env.EXPENSE_KV.get('summary:current', 'json');
  assert.ok(stored, 'cron 이 요약을 저장해야 함');
  assert.equal(stored.total, 507150);
});

test('OPTIONS preflight 은 인증 없이 CORS 헤더를 돌려줌', async () => {
  installFetchStub();
  const res = await worker.fetch(
    new Request('https://w.example.com/summary', { method: 'OPTIONS' }),
    makeEnv(),
  );
  assert.equal(res.status, 204);
  assert.equal(res.headers.get('access-control-allow-origin'), '*');
  assert.match(res.headers.get('access-control-allow-headers'), /authorization/);
});

test('일반 응답에도 CORS 헤더가 붙음', async () => {
  installFetchStub({ cardRows: CARD_ROWS, bankRows: BANK_ROWS });
  const res = await worker.fetch(req('/refresh', 'super-secret-token'), makeEnv());
  assert.equal(res.headers.get('access-control-allow-origin'), '*');
});

test('CORS를 열어도 토큰 없으면 여전히 401', async () => {
  installFetchStub();
  const res = await worker.fetch(req('/summary'), makeEnv());
  assert.equal(res.status, 401);
  assert.equal(res.headers.get('access-control-allow-origin'), '*');
});

test('없는 경로는 404', async () => {
  installFetchStub();
  const res = await worker.fetch(req('/nope', 'super-secret-token'), makeEnv());
  assert.equal(res.status, 404);
});
