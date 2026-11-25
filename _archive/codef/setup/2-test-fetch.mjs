#!/usr/bin/env node
/**
 * 2단계: 실제로 내역이 넘어오는지 확인
 *
 * 이 스크립트가 중요한 이유: CODEF는 카드사마다 응답 필드 이름이 조금씩 다릅니다.
 * --raw 옵션으로 실제 필드 이름을 눈으로 확인하고, 혹시 다르면
 * worker/src/normalize.js 의 후보 목록에 한 줄만 추가하면 됩니다.
 *
 * 실행:
 *   node 2-test-fetch.mjs           → 정규화된 결과 + 집계 미리보기
 *   node 2-test-fetch.mjs --raw     → CODEF 원본 응답 필드까지 전부 출력
 */

import { readFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { normalizeCardRows, normalizeBankRows } from '../worker/src/normalize.js';
import { buildSummary, currentMonthRange, kstParts } from '../worker/src/aggregate.js';
import { toRows } from '../worker/src/codef.js';

const RAW = process.argv.includes('--raw');
// .pathname 은 윈도우에서 "/C:/..." 가 되어 파일을 못 찾는다 (fileURLToPath 필수)
const ENV_PATH = fileURLToPath(new URL('./.env', import.meta.url));

if (!existsSync(ENV_PATH)) {
  console.error('\n❌ .env 가 없습니다. 1단계를 먼저 실행하세요.\n');
  process.exit(1);
}

const env = {};
for (const line of readFileSync(ENV_PATH, 'utf8').split('\n')) {
  const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
  if (m) env[m[1]] = m[2].replace(/^["']|["']$/g, '');
}

const DOMAIN = {
  product: 'https://api.codef.io',
  demo: 'https://development.codef.io',
  sandbox: 'https://sandbox.codef.io',
}[(env.CODEF_ENV || 'product').toLowerCase()];

// 기관을 여러 개 등록했으면 인자로 골라서 테스트할 수 있다:  npm run step2 -- 0302
const argOrg = process.argv.slice(2).find((a) => /^\d{4}$/.test(a));
const ORG = argOrg || env.ORGANIZATION;
const CONNECTED_ID = env[`CONNECTED_ID_${ORG}`] || (argOrg ? '' : env.CONNECTED_ID);
const BUSINESS_TYPE = env[`BUSINESS_TYPE_${ORG}`] || (argOrg ? 'card' : env.BUSINESS_TYPE || 'card');

for (const [key, val] of [
  ['CODEF_CLIENT_ID', env.CODEF_CLIENT_ID],
  ['CODEF_CLIENT_SECRET', env.CODEF_CLIENT_SECRET],
  ['ORGANIZATION', ORG],
  [`CONNECTED_ID_${ORG}`, CONNECTED_ID],
]) {
  if (!val) {
    console.error(`\n❌ .env 에 ${key} 가 없습니다. 해당 기관으로 1단계를 먼저 끝내세요.\n`);
    process.exit(1);
  }
}
console.log(`\n▶ 기관 ${ORG} (${BUSINESS_TYPE}) 로 조회합니다.`);

async function getToken() {
  const basic = Buffer.from(`${env.CODEF_CLIENT_ID}:${env.CODEF_CLIENT_SECRET}`).toString('base64');
  const res = await fetch('https://oauth.codef.io/oauth/token', {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/x-www-form-urlencoded',
      Authorization: `Basic ${basic}`,
    },
    body: 'grant_type=client_credentials&scope=read',
  });
  if (!res.ok) throw new Error(`토큰 발급 실패 HTTP ${res.status}: ${await res.text()}`);
  return (await res.json()).access_token;
}

async function post(path, body, token) {
  const res = await fetch(DOMAIN + path, {
    method: 'POST',
    headers: { Accept: 'application/json', Authorization: `Bearer ${token}` },
    body: encodeURIComponent(JSON.stringify(body)),
  });
  const text = await res.text();
  try {
    return JSON.parse(decodeURIComponent(text.replace(/\+/g, ' ')));
  } catch {
    return JSON.parse(text);
  }
}

const won = (n) => n.toLocaleString('ko-KR') + '원';

// 다른 달도 보고 싶을 때: node 2-test-fetch.mjs --month 2026-07
// (실제 배포되는 위젯은 항상 "이번 달 1일부터 오늘까지"만 보여준다 — 이건 확인용 스크립트에서만 되는 기능)
const monthArg = process.argv.find((a) => /^\d{4}-\d{2}$/.test(a));
let now = new Date();
if (monthArg) {
  const [y, m] = monthArg.split('-').map(Number);
  const today = kstParts();
  if (y !== today.year || m !== today.month) {
    // 지나간 달이면 그 달의 마지막 날로 "현재 시각"을 맞춰서, 1일부터 그 달 말일까지 전체를 조회한다.
    // UTC 03:00 = KST 12:00 이라 자정 근처 날짜 경계 문제가 없다.
    const lastDay = new Date(Date.UTC(y, m, 0)).getUTCDate();
    now = new Date(Date.UTC(y, m - 1, lastDay, 3, 0, 0));
  }
}

const range = currentMonthRange(now);
const isBank = BUSINESS_TYPE === 'bank';

console.log(`\n⏳ ${range.startDate} ~ ${range.endDate} 내역 조회 중... (10~30초)\n`);

const token = await getToken();

const path = isBank
  ? '/v1/kr/bank/p/account/transaction-list'
  : '/v1/kr/card/p/account/approval-list';

const body = isBank
  ? {
      connectedId: CONNECTED_ID,
      organization: ORG,
      account: env[`ACCOUNT_NO_${ORG}`] ?? env.ACCOUNT_NO ?? '',
      startDate: range.startDate,
      endDate: range.endDate,
      orderBy: '0',
      inquiryType: '1',
      birthDate: env.BIRTH_DATE ?? '',
      accountPassword: env.ACCOUNT_PASSWORD_ENC ?? '',
    }
  : {
      connectedId: CONNECTED_ID,
      organization: ORG,
      birthDate: env.BIRTH_DATE ?? '',
      startDate: range.startDate,
      endDate: range.endDate,
      orderBy: '0',
      // "1" = 전체조회 (그 로그인의 카드 전부). "0"은 cardNo 필수라 한 장만 나온다.
      inquiryType: '1',
      cardNo: env[`LOGIN_CARD_NO_${ORG}`] ?? env.CARD_NO ?? '',
      // 현대카드는 아이디로그인 시 필수(CF-12401), KB는 카드소지확인 시 필요(CF-12108).
      // set-card-password.mjs 가 기관별로 넣어준다.
      loginCardNo: env[`LOGIN_CARD_NO_${ORG}`] ?? env.LOGIN_CARD_NO ?? '',
      cardPassword: env[`CARD_PASSWORD_ENC_${ORG}`] ?? env.CARD_PASSWORD_ENC ?? '',
      memberStoreInfoType: '0',
    };

const result = await post(path, body, token);
const code = result?.result?.code;

if (code !== 'CF-00000') {
  console.error(`❌ 조회 실패: ${code} ${result?.result?.message ?? ''}`);
  console.error(`   ${result?.result?.extraMessage ?? ''}\n`);
  console.error(JSON.stringify(result, null, 2));
  process.exit(1);
}

const rows = toRows(result.data);
console.log(`✅ 원본 ${rows.length}건 수신\n`);

if (rows.length === 0) {
  console.log('내역이 0건입니다. 이번 달 사용 내역이 정말 없거나, 조회 조건을 확인해야 합니다.\n');
  process.exit(0);
}

if (RAW) {
  console.log('─── CODEF 원본 필드 (첫 3건) ───');
  console.log(JSON.stringify(rows.slice(0, 3), null, 2));
  console.log('\n─── 이 응답에 들어있는 필드 이름 전체 ───');
  console.log(Object.keys(rows[0]).join('\n'));
  console.log('');
}

const records = isBank
  ? normalizeBankRows(rows, env.ORGANIZATION)
  : normalizeCardRows(rows, env.ORGANIZATION);

console.log(`─── 정규화 결과: ${records.length}건 ───`);
if (records.length === 0) {
  console.log('\n⚠️  원본은 있는데 정규화가 0건입니다. 필드 이름이 다를 가능성이 큽니다.');
  console.log('   --raw 로 다시 실행해서 실제 필드 이름을 확인한 뒤,');
  console.log('   worker/src/normalize.js 상단의 후보 배열에 추가하세요.\n');
  process.exit(1);
}

// 금액 높은 순으로 보고 싶을 때: node 2-test-fetch.mjs --top (기본 상위 20건) 또는 --top=5
const topArg = process.argv.find((a) => a === '--top' || /^--top=\d+$/.test(a));
if (topArg) {
  const topN = topArg.includes('=') ? Number(topArg.split('=')[1]) : 20;
  const sorted = [...records].sort((a, b) => b.amount - a.amount).slice(0, topN);
  console.log(`─── 금액 높은 순 상위 ${sorted.length}건 ───`);
  for (const r of sorted) {
    console.log(`  ${won(r.amount).padStart(12)}  ${r.date} ${r.time.padEnd(5)}  ${r.merchant}`);
  }
} else {
  for (const r of records.slice(0, 10)) {
    console.log(`  ${r.date} ${r.time.padEnd(5)} ${won(r.amount).padStart(12)}  ${r.merchant}`);
  }
  if (records.length > 10) console.log(`  ... 외 ${records.length - 10}건`);
}

const summary = buildSummary(records, { budget: Number(env.BUDGET) || 0, now });
console.log(`
─── 위젯에 표시될 요약 ───
  기간        ${summary.periodStart} ~ ${summary.periodEnd}
  총 지출     ${won(summary.total)}
  건수        ${summary.transactionCount}건
  하루 평균   ${won(summary.dailyAverage)}
  이달 예상   ${won(summary.projectedMonth)}

  카테고리 상위:
${summary.byCategory.slice(0, 5).map((c) => `    ${c.name.padEnd(12)} ${won(c.amount).padStart(12)}  (${c.count}건)`).join('\n')}

여기까지 잘 나왔으면 3단계(서버 배포)로 넘어가세요.
`);
