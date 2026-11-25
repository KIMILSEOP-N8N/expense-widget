#!/usr/bin/env node
/**
 * 1단계: 커넥티드아이디(connectedId) 발급
 *
 * CODEF에 "이 카드사/은행 계정으로 내 내역을 긁어와도 된다"고 등록하는 과정입니다.
 * 여기서만 카드사 비밀번호를 다루며, RSA로 암호화해서 보냅니다.
 * 한 번 발급받은 connectedId는 계속 재사용하므로 이 스크립트는 최초 1회만 돌립니다.
 *
 * 실행:  node 1-create-connected-id.mjs
 */

import crypto from 'node:crypto';
import constants from 'node:constants';
import readline from 'node:readline/promises';
import { stdin, stdout } from 'node:process';
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

// .pathname 은 윈도우에서 "/C:/..." 처럼 앞에 슬래시가 붙어 파일을 못 찾는다.
// fileURLToPath 를 써야 맥·윈도우 양쪽에서 동작한다.
const ENV_PATH = fileURLToPath(new URL('./.env', import.meta.url));

// ---------- .env 읽기 ----------
function loadEnv() {
  if (!existsSync(ENV_PATH)) {
    console.error('\n❌ .env 파일이 없습니다.');
    console.error('   .env.example 을 복사해서 .env 로 만들고 값을 채운 뒤 다시 실행하세요.\n');
    console.error('   cp .env.example .env\n');
    process.exit(1);
  }
  const env = {};
  for (const line of readFileSync(ENV_PATH, 'utf8').split('\n')) {
    // 숫자도 허용해야 CONNECTED_ID_0302 같은 기관별 키가 잡힌다
    const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
    if (m) env[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
  return env;
}

const env = loadEnv();
const SERVICE = (env.CODEF_ENV || 'product').toLowerCase();
const DOMAIN = {
  product: 'https://api.codef.io',
  demo: 'https://development.codef.io',
  sandbox: 'https://sandbox.codef.io',
}[SERVICE];

for (const key of ['CODEF_CLIENT_ID', 'CODEF_CLIENT_SECRET', 'CODEF_PUBLIC_KEY']) {
  if (!env[key]) {
    console.error(`\n❌ .env 에 ${key} 가 비어 있습니다. CODEF 홈페이지 > 키 관리에서 복사해 넣으세요.\n`);
    process.exit(1);
  }
}

// ---------- RSA 암호화 (CODEF 규격: PKCS#1 v1.5) ----------
function encryptRSA(plainText) {
  return crypto
    .publicEncrypt(
      {
        key: `-----BEGIN PUBLIC KEY-----\n${env.CODEF_PUBLIC_KEY}\n-----END PUBLIC KEY-----`,
        padding: constants.RSA_PKCS1_PADDING,
      },
      Buffer.from(plainText),
    )
    .toString('base64');
}

// ---------- CODEF 통신 ----------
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
  if (!res.ok) {
    console.error(`\n❌ 토큰 발급 실패 (HTTP ${res.status}). CLIENT_ID / CLIENT_SECRET 을 확인하세요.`);
    console.error(await res.text());
    process.exit(1);
  }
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

// ---------- 메인 ----------
const rl = readline.createInterface({ input: stdin, output: stdout });

/**
 * 비밀번호 입력.
 *
 * 화면 가리기(마스킹)를 시도했다가 되돌렸습니다 — readline 의 output 을 바꾸면
 * 실제 터미널에서 키 입력을 못 받습니다(가짜 스트림 테스트로는 안 잡히는 문제).
 * 그래서 그냥 평범하게 받고, 대신 입력이 끝나면 화면·스크롤백을 지웁니다.
 */
const askSecret = async (query) => (await rl.question(query)).trim();

/** 입력한 비밀번호가 터미널 스크롤백에 남지 않도록 지웁니다. 2J=화면, 3J=스크롤백 */
function clearScrollback() {
  if (stdout.isTTY) stdout.write('\x1b[2J\x1b[3J\x1b[H');
}

console.log(`
┌────────────────────────────────────────────┐
│  커넥티드아이디 발급  (${SERVICE.padEnd(8)}환경)        │
└────────────────────────────────────────────┘

카드사/은행 로그인 정보를 입력합니다.
비밀번호는 입력하는 동안 화면에 보입니다. 입력이 끝나면 화면을 자동으로 지웁니다.
RSA로 암호화되어 CODEF로만 전송되며, 파일에는 저장되지 않습니다.
`);

const businessType = (await rl.question('기관 종류 (card = 카드사, bank = 은행) [card]: ')).trim() || 'card';
// CODEF 공식 규격(계정 등록 API, developer.codef.io/common-guide/connected-id/register):
// businessType은 "card"/"bank" 같은 영단어가 아니라 은행/저축은행=BK, 카드=CD, 증권=ST, 보험=IS 코드다.
// businessType 변수 자체는 "card"/"bank" 그대로 두고(.env・2단계 스크립트가 이 표기를 그대로 씀),
// CODEF로 보낼 때만 코드로 변환한다.
const BUSINESS_TYPE_CODE = { card: 'CD', bank: 'BK', stock: 'ST', insurance: 'IS' };
const businessTypeCode = BUSINESS_TYPE_CODE[businessType] || businessType.toUpperCase();
const organization = (await rl.question('기관코드 4자리 (CODEF 개발가이드 > 기관코드에서 확인): ')).trim();
// CODEF 공식 규격: loginType 0 = 인증서, 1 = 아이디/패스워드.
// (예전 코드는 이게 반대로 되어 있어서 아이디/비밀번호로 등록해도 CODEF는 인증서 방식으로 해석했다 —
//  CF-04009 "계정 정보 암호화 도중 에러"의 실제 원인.)
const loginType = (await rl.question('로그인 방식 (0 = 인증서, 1 = 아이디/비밀번호) [1]: ')).trim() || '1';

const account = {
  countryCode: 'KR',
  businessType: businessTypeCode,
  clientType: 'P', // P = 개인
  organization,
  loginType,
};

if (loginType === '1') {
  account.id = (await rl.question('홈페이지 아이디: ')).trim();
  const pw = await askSecret('홈페이지 비밀번호: ');
  account.password = encryptRSA(pw);

  // 현대카드(0302)는 2025-10-30부터 아이디로그인에 카드번호+카드비밀번호(4자리)가
  // 계정 "등록" 단계(/v1/account/create)에서부터 필수다 (CF-12401 reqCardNo).
  // KB카드(0301)는 평소엔 필요 없고 '카드소지확인' 요청이 뜰 때만 필요(비번 앞 2자리).
  if (businessTypeCode === 'CD') {
    const isHyundai = organization === '0302';
    if (isHyundai) {
      console.log('\n현대카드는 카드번호와 카드 비밀번호(4자리)가 등록 시 반드시 필요합니다.');
    }
    const cardNoPrompt = isHyundai
      ? '카드번호 (숫자만, 필수): '
      : "카드번호 (KB '카드소지확인' 요청이 뜰 때만 필요 — 모르면 그냥 Enter) []: ";
    const cardNo = (await rl.question(cardNoPrompt)).trim().replace(/\D/g, '');
    if (cardNo) {
      account.cardNo = cardNo;
      const hint = isHyundai ? '4자리' : '앞 2자리';
      console.log('⚠️  카드 비밀번호를 3회 틀리면 카드사 계정이 잠깁니다 — 정확히 입력하세요.');
      const cardPw = await askSecret(`카드 비밀번호 (${hint}): `);
      account.cardPassword = encryptRSA(cardPw);
    } else if (isHyundai) {
      console.error('\n❌ 현대카드는 카드번호 없이 등록할 수 없습니다. 다시 실행해서 입력해주세요.\n');
      process.exit(1);
    }
  }
} else {
  console.log('\n인증서 방식은 der/key 파일 경로가 필요합니다.');
  const derPath = (await rl.question('인증서 signCert.der 경로: ')).trim();
  const keyPath = (await rl.question('인증서 signPri.key 경로: ')).trim();
  const certPw = await askSecret('인증서 비밀번호: ');
  account.derFile = readFileSync(derPath).toString('base64');
  account.keyFile = readFileSync(keyPath).toString('base64');
  account.password = encryptRSA(certPw);
}

rl.close();

// 입력이 끝났으니 비밀번호가 찍힌 화면을 지운다 (스크롤백 포함)
clearScrollback();

console.log(`커넥티드아이디 발급 — 기관 ${organization} (${businessType}), ${SERVICE} 환경`);
console.log('(비밀번호가 남지 않도록 화면을 지웠습니다)');
console.log('\n⏳ CODEF에 계정 등록 중... (카드사 로그인을 시도하므로 10~30초 걸릴 수 있습니다)');

const token = await getToken();
const result = await post('/v1/account/create', { accountList: [account] }, token);

const code = result?.result?.code;
if (code !== 'CF-00000') {
  console.error(`\n❌ 등록 실패: ${code} ${result?.result?.message ?? ''}`);
  console.error(`   ${result?.result?.extraMessage ?? ''}`);
  console.error('\n자주 나오는 원인:');
  console.error('  · 기관코드가 틀림 → CODEF 개발가이드의 기관코드 표를 다시 확인');
  console.error('  · 아이디/비밀번호 오타');
  console.error('  · 해당 기관이 정식(product) 서비스 구독에 포함되지 않음');
  console.error('\n전체 응답:');
  console.error(JSON.stringify(result, null, 2));
  process.exit(1);
}

const connectedId = result?.data?.connectedId;
console.log(`
✅ 발급 완료!

   connectedId: ${connectedId}

이 값을 2단계 스크립트와 서버 설정(ACCOUNTS)에 사용합니다.
비밀번호와 달리 이 값은 노출돼도 CODEF 클라이언트 키 없이는 쓸 수 없지만,
그래도 공개 저장소에 올리지는 마세요.
`);

// 편의를 위해 .env 에 이어붙여 둡니다.
// 기관을 여러 개 등록하면 CONNECTED_ID= 줄이 계속 쌓이고 파서는 '마지막 것'만 잡으므로,
// 기관별 키(CONNECTED_ID_0302 등)도 같이 남겨서 3단계가 정확히 골라 쓸 수 있게 한다.
const line =
  `\n# ${organization} (${businessType}) 발급: ${new Date().toISOString()}\n` +
  `CONNECTED_ID_${organization}=${connectedId}\n` +
  `BUSINESS_TYPE_${organization}=${businessType}\n` +
  `CONNECTED_ID=${connectedId}\n` +
  `ORGANIZATION=${organization}\n` +
  `BUSINESS_TYPE=${businessType}\n`;
writeFileSync(ENV_PATH, readFileSync(ENV_PATH, 'utf8') + line);
console.log(`   (.env 에 CONNECTED_ID_${organization} 로 저장해 두었습니다 — 3단계가 자동으로 골라 씁니다)\n`);
