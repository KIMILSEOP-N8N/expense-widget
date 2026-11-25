#!/usr/bin/env node
/**
 * 3단계: 서버에 넣을 시크릿 값 만들기
 *
 *  · ACCOUNTS  : 조회할 카드/계좌 목록 (JSON)
 *  · API_TOKEN : 위젯이 서버에 접속할 때 쓸 임의의 비밀 문자열
 *  · 계좌 비밀번호가 필요한 은행이면 RSA 암호문도 여기서 만듭니다.
 *    (암호문을 그대로 서버에 넣으므로, 서버는 평문 비밀번호를 절대 갖지 않습니다)
 *
 * 실행:  node 3-make-secrets.mjs
 */

import crypto from 'node:crypto';
import constants from 'node:constants';
import readline from 'node:readline/promises';
import { stdin, stdout } from 'node:process';
import { readFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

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

const encryptRSA = (text) =>
  crypto
    .publicEncrypt(
      {
        key: `-----BEGIN PUBLIC KEY-----\n${env.CODEF_PUBLIC_KEY}\n-----END PUBLIC KEY-----`,
        padding: constants.RSA_PKCS1_PADDING,
      },
      Buffer.from(text),
    )
    .toString('base64');

const rl = readline.createInterface({ input: stdin, output: stdout });

console.log(`
┌────────────────────────────────────┐
│  서버에 넣을 시크릿 만들기          │
└────────────────────────────────────┘

조회할 카드/계좌를 하나씩 등록합니다. 다 넣었으면 그냥 Enter를 치세요.
(1단계를 카드사마다 반복해서 connectedId를 여러 개 만들어 두면 여기서 다 합칠 수 있습니다)
`);

const accounts = [];
let first = true;

while (true) {
  const prompt = first
    ? '\n표시할 이름 (예: 신한카드): '
    : '\n표시할 이름 (그만하려면 Enter): ';
  const name = (await rl.question(prompt)).trim();
  if (!name) {
    if (first) {
      console.log('최소 1개는 등록해야 합니다.');
      continue;
    }
    break;
  }
  first = false;

  const type = (await rl.question('  종류 (card / bank) [card]: ')).trim() || 'card';
  const organization = (await rl.question(`  기관코드 [${env.ORGANIZATION ?? ''}]: `)).trim() || env.ORGANIZATION;
  // 1단계가 기관별로 CONNECTED_ID_<기관코드> 를 남겨두므로 그걸 우선 쓴다.
  // (기관을 여러 개 등록하면 CONNECTED_ID 는 마지막 것만 남아 엉뚱한 값이 들어간다)
  const defaultConnectedId = env[`CONNECTED_ID_${organization}`] ?? env.CONNECTED_ID ?? '';
  const connectedId =
    (await rl.question(`  connectedId [${defaultConnectedId.slice(0, 12)}...]: `)).trim() || defaultConnectedId;
  if (!connectedId) {
    console.log('  ⚠️  connectedId 가 비어 있습니다. 1단계를 이 기관코드로 먼저 실행하세요.');
  }
  const birthDate = (await rl.question('  생년월일 6자리 (필요 없으면 Enter): ')).trim();

  const entry = { type, name, organization, connectedId };
  if (birthDate) entry.birthDate = birthDate;

  if (type === 'bank') {
    entry.account = (await rl.question('  계좌번호 (숫자만): ')).trim();
    const pw = (await rl.question('  계좌 비밀번호 4자리 (필요 없으면 Enter): ')).trim();
    if (pw) entry.accountPassword = encryptRSA(pw);
    console.log('  ℹ️  카드대금 출금은 카드 내역과 중복되므로 적요에 "카드"가 들어가면 자동 제외됩니다.');
  } else {
    // 현대카드(0302): 2025-10-30부터 아이디로그인에 카드 비밀번호 인증이 추가됨.
    //   loginCardNo + cardPassword(4자리)가 없으면 CF-12401 로 아예 조회가 안 된다.
    // KB카드(0301): 평소엔 불필요. '카드소지확인' 페이지로 넘어갈 때만 필요(CF-12108),
    //   이때는 카드번호 전체 + 카드비밀번호 "앞 2자리".
    console.log('  ℹ️  현대카드(0302)는 카드번호 + 카드비밀번호 4자리가 필수입니다.');
    console.log('     KB카드(0301)는 보통 없어도 되고, CF-12108 오류가 날 때만 필요합니다(비번 앞 2자리).');
    console.log('     ⚠️  카드 비밀번호를 3회 틀리면 카드사 계정이 잠깁니다. 확실할 때만 입력하세요.');
    const cardNo = (await rl.question('  카드번호 (숫자만, 필요 없으면 Enter): ')).trim();
    if (cardNo) {
      entry.loginCardNo = cardNo;
      entry.cardNo = cardNo;
      const cpw = (await rl.question('  카드 비밀번호 (현대=4자리 / KB=앞2자리, 건너뛰려면 Enter): ')).trim();
      if (cpw) entry.cardPassword = encryptRSA(cpw);
    }
  }

  accounts.push(entry);
  console.log(`  ✓ ${name} 등록됨 (현재 ${accounts.length}개)`);
}

rl.close();

const apiToken = crypto.randomBytes(32).toString('base64url');
const accountsJson = JSON.stringify(accounts);

console.log(`
════════════════════════════════════════════════════════
 아래 명령을 worker 폴더에서 하나씩 실행하세요.
 각 명령을 실행하면 값을 붙여넣으라고 물어봅니다.
════════════════════════════════════════════════════════

cd ../worker

npx wrangler secret put CODEF_CLIENT_ID
   → ${env.CODEF_CLIENT_ID}

npx wrangler secret put CODEF_CLIENT_SECRET
   → ${env.CODEF_CLIENT_SECRET}

npx wrangler secret put API_TOKEN
   → ${apiToken}

npx wrangler secret put ACCOUNTS
   → ${accountsJson}

════════════════════════════════════════════════════════
 API_TOKEN 은 iOS 앱 설정 화면에도 똑같이 입력해야 합니다.
 위 값을 메모장에 복사해 두세요. (다시 볼 수 없습니다)
════════════════════════════════════════════════════════
`);
