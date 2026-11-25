/**
 * 지출 위젯 백엔드 (Cloudflare Worker)
 *
 *  [Cron 매시간]  CODEF 조회 → 집계 → KV 저장
 *  [GET /summary] KV에 저장된 요약을 즉시 반환 (위젯이 호출)
 *
 * 위젯이 CODEF를 직접 부르지 않는 이유: CODEF는 스크래핑 기반이라 응답에
 * 수 초~수십 초가 걸립니다. 위젯 실행 예산으로는 감당이 안 되므로,
 * 느린 작업은 Cron이 미리 해두고 위젯은 완성된 JSON만 가져갑니다.
 */

import { DOMAINS, PRODUCT, getAccessToken, requestProduct, toRows } from './codef.js';
import {
  normalizeCardRows,
  normalizeBankRows,
  DEFAULT_BANK_EXCLUDES,
} from './normalize.js';
import { buildSummary, currentMonthRange } from './aggregate.js';

const KV_SUMMARY = 'summary:current';
const KV_TOKEN = 'codef:token';

/**
 * 브라우저에서 이 API를 바로 부를 수 있게 열어둡니다.
 * (Xcode 없이 웹 미리보기로 먼저 테스트하기 위한 것)
 * 쿠키를 쓰지 않고 Bearer 토큰으로만 인증하므로 '*' 로 열어도 토큰 없이는 아무것도 못 봅니다.
 */
const CORS_HEADERS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, OPTIONS',
  'access-control-allow-headers': 'authorization, content-type',
  'access-control-max-age': '86400',
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body, null, 2), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      ...CORS_HEADERS,
    },
  });
}

function authorized(request, env) {
  const header = request.headers.get('authorization') ?? '';
  const token = header.replace(/^Bearer\s+/i, '').trim();
  if (!env.API_TOKEN) return false;
  // 길이가 달라도 짧은 쪽이 먼저 새지 않도록 단순 비교 대신 고정 시간 비교
  return timingSafeEqual(token, env.API_TOKEN);
}

function timingSafeEqual(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string') return false;
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

/** 토큰을 KV에 캐시해 매 조회마다 재발급하지 않도록 */
async function cachedToken(env) {
  const cached = await env.EXPENSE_KV.get(KV_TOKEN, 'json');
  if (cached && cached.expiresAt > Date.now() + 60_000) return cached.token;

  const { token, expiresIn } = await getAccessToken(env.CODEF_CLIENT_ID, env.CODEF_CLIENT_SECRET);
  await env.EXPENSE_KV.put(
    KV_TOKEN,
    JSON.stringify({ token, expiresAt: Date.now() + expiresIn * 1000 }),
    { expirationTtl: Math.max(expiresIn - 120, 120) },
  );
  return token;
}

function parseAccounts(env) {
  try {
    const parsed = JSON.parse(env.ACCOUNTS ?? '[]');
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    throw new Error('ACCOUNTS 시크릿이 올바른 JSON 배열이 아닙니다.');
  }
}

/** 등록된 계정 전부를 조회해 지출 레코드로 합칩니다. */
async function collectRecords(env, now) {
  const accounts = parseAccounts(env);
  if (accounts.length === 0) throw new Error('ACCOUNTS 가 비어 있습니다. 셋업 가이드 4단계를 확인하세요.');

  const domain = DOMAINS[env.CODEF_ENV ?? 'product'] ?? DOMAINS.product;
  const token = await cachedToken(env);
  const range = currentMonthRange(now);

  const records = [];
  const sourceStatus = [];

  for (const acct of accounts) {
    const label = acct.name || acct.organization;
    try {
      if (acct.type === 'card') {
        const res = await requestProduct({
          domain,
          token,
          path: PRODUCT.cardApproval,
          body: {
            connectedId: acct.connectedId,
            organization: acct.organization,
            birthDate: acct.birthDate ?? '',
            startDate: range.startDate,
            endDate: range.endDate,
            orderBy: '0',
            // "1" = 전체조회, "0" = 카드별 조회(cardNo 필수).
            // 한 로그인에 카드가 여러 장이면(예: KB국민카드 + 쿠팡와우카드)
            // "0"으로는 한 장만 나오므로 기본을 "1"로 둔다.
            inquiryType: acct.inquiryType ?? '1',
            cardNo: acct.cardNo ?? '',
            // 현대카드: 아이디로그인에 카드 비밀번호 인증이 추가돼(2025-10-30)
            //   loginCardNo + cardPassword(4자리)가 필수. 없으면 CF-12401.
            // KB카드: '카드소지확인' 페이지로 넘어가는 경우에만 필요(CF-12108).
            //   cardNo(전체) + cardPassword(앞 2자리).
            // cardPassword 는 셋업 스크립트가 RSA로 미리 암호화한 값 (평문 아님).
            loginCardNo: acct.loginCardNo ?? '',
            cardPassword: acct.cardPassword ?? '',
            memberStoreInfoType: '0',
          },
        });
        if (!res.ok) throw new Error(`${res.code} ${res.message} ${res.extraMessage}`);
        const rows = toRows(res.data);
        records.push(...normalizeCardRows(rows, label));
        sourceStatus.push({ name: label, status: 'ok', rows: rows.length });
      } else if (acct.type === 'bank') {
        const res = await requestProduct({
          domain,
          token,
          path: PRODUCT.bankTransaction,
          body: {
            connectedId: acct.connectedId,
            organization: acct.organization,
            account: acct.account,
            startDate: range.startDate,
            endDate: range.endDate,
            orderBy: '0',
            inquiryType: '1',
            birthDate: acct.birthDate ?? '',
            // 셋업 스크립트가 미리 RSA 암호화해 둔 값 (평문 비밀번호 아님)
            accountPassword: acct.accountPassword ?? '',
          },
        });
        if (!res.ok) throw new Error(`${res.code} ${res.message} ${res.extraMessage}`);
        const rows = toRows(res.data);
        records.push(
          ...normalizeBankRows(rows, label, {
            excludePatterns: acct.excludePatterns ?? DEFAULT_BANK_EXCLUDES,
          }),
        );
        sourceStatus.push({ name: label, status: 'ok', rows: rows.length });
      } else {
        sourceStatus.push({ name: label, status: 'skipped', error: `알 수 없는 type: ${acct.type}` });
      }
    } catch (err) {
      // 한 곳이 실패해도 나머지는 살립니다
      sourceStatus.push({ name: label, status: 'error', error: String(err.message ?? err) });
    }
  }

  return { records, sourceStatus };
}

async function refresh(env, now = new Date()) {
  const { records, sourceStatus } = await collectRecords(env, now);
  const summary = buildSummary(records, {
    now,
    budget: Number(env.BUDGET) || 0,
  });
  summary.sourceStatus = sourceStatus;
  // 일부 기관만 실패한 경우에도 위젯이 경고를 띄울 수 있게 알려줍니다.
  // 이게 없으면 총액만 조용히 낮게 나와서, 사용자가 덜 썼다고 착각합니다.
  summary.hasSourceError = sourceStatus.some((s) => s.status === 'error');

  const anyOk = sourceStatus.some((s) => s.status === 'ok');
  if (!anyOk) {
    // 전부 실패면 기존 값을 덮어쓰지 않습니다 (위젯이 0원으로 깜빡이는 것 방지)
    const previous = await env.EXPENSE_KV.get(KV_SUMMARY, 'json');
    if (previous) {
      previous.sourceStatus = sourceStatus;
      previous.hasSourceError = true;
      previous.stale = true;
      return previous;
    }
  }

  await env.EXPENSE_KV.put(KV_SUMMARY, JSON.stringify(summary));
  return summary;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    // 브라우저 preflight. 인증 검사보다 먼저 처리해야 합니다.
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    if (url.pathname === '/health') {
      return json({ ok: true, time: new Date().toISOString() });
    }

    if (!authorized(request, env)) {
      return json({ error: '인증 실패. Authorization: Bearer <API_TOKEN> 헤더를 확인하세요.' }, 401);
    }

    try {
      if (url.pathname === '/summary') {
        const cached = await env.EXPENSE_KV.get(KV_SUMMARY, 'json');
        if (cached) return json(cached);
        return json(await refresh(env)); // 최초 1회는 즉석 조회
      }

      if (url.pathname === '/refresh') {
        return json(await refresh(env));
      }

      return json({ error: 'Not found', paths: ['/summary', '/refresh', '/health'] }, 404);
    } catch (err) {
      return json({ error: String(err.message ?? err) }, 500);
    }
  },

  async scheduled(event, env, ctx) {
    ctx.waitUntil(
      refresh(env).catch((err) => console.error('cron refresh 실패:', err)),
    );
  },
};
