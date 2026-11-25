#!/usr/bin/env node
/**
 * (선택) 카드번호 + 카드 비밀번호를 .env 에 암호화해서 넣어둡니다.
 *
 * 왜 필요한가:
 *  · 현대카드(0302)는 2025-10-30부터 아이디로그인에 카드 비밀번호 인증이 추가됐습니다.
 *    카드번호(loginCardNo) + 카드비밀번호(cardPassword) 없이 조회하면 CF-12401 로 막힙니다.
 *  · KB카드(0301)는 평소엔 필요 없고, '카드소지확인' 페이지가 뜰 때만 필요합니다(CF-12108).
 *    이 경우 카드비밀번호는 앞 2자리만 넣습니다.
 *
 * 비밀번호는 RSA(PKCS#1 v1.5)로 암호화해서 저장하므로 .env 에 평문이 남지 않습니다.
 *
 * 실행:  npm run set-card-pw
 */

import crypto from 'node:crypto';
import constants from 'node:constants';
import readline from 'node:readline/promises';
import { stdin, stdout } from 'node:process';
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const ENV_PATH = fileURLToPath(new URL('./.env', import.meta.url));
if (!existsSync(ENV_PATH)) {
  console.error('\n❌ .env 가 없습니다. 먼저 1단계를 실행하세요.\n');
  process.exit(1);
}

const env = {};
for (const line of readFileSync(ENV_PATH, 'utf8').split('\n')) {
  const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
  if (m) env[m[1]] = m[2].replace(/^["']|["']$/g, '');
}

if (!env.CODEF_PUBLIC_KEY) {
  console.error('\n❌ .env 에 CODEF_PUBLIC_KEY 가 없습니다.\n');
  process.exit(1);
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
┌──────────────────────────────────────────────┐
│  카드번호 · 카드 비밀번호 등록                 │
└──────────────────────────────────────────────┘

현대카드(0302)는 이 값이 없으면 내역 조회가 아예 안 됩니다 (CF-12401).
KB카드(0301)는 보통 필요 없고, CF-12108 오류가 날 때만 넣으면 됩니다.

⚠️  카드 비밀번호를 3회 틀리면 카드사 계정이 잠깁니다 (CF-12834).
    확실하지 않으면 카드사 앱/홈페이지에서 먼저 확인하고 오세요.
`);

const organization = (await rl.question(`기관코드 [${env.ORGANIZATION ?? '0302'}]: `)).trim()
  || env.ORGANIZATION || '0302';
const cardNo = (await rl.question('카드번호 (숫자만, 16자리): ')).trim().replace(/\D/g, '');

if (!cardNo) {
  console.error('\n❌ 카드번호가 비었습니다. 중단합니다.\n');
  rl.close();
  process.exit(1);
}

const hint = organization === '0301' ? '앞 2자리' : '4자리';
const pw = (await rl.question(`카드 비밀번호 (${hint}): `)).trim();
rl.close();

// 입력이 끝났으니 비밀번호가 찍힌 화면을 지운다 (2J=화면, 3J=스크롤백)
if (stdout.isTTY) stdout.write('\x1b[2J\x1b[3J\x1b[H');

if (!pw) {
  console.error('\n❌ 비밀번호가 비었습니다. 중단합니다.\n');
  process.exit(1);
}

const encrypted = encryptRSA(pw);

const block =
  `\n# ${organization} 카드 인증 정보 등록: ${new Date().toISOString()}\n` +
  `LOGIN_CARD_NO_${organization}=${cardNo}\n` +
  `CARD_PASSWORD_ENC_${organization}=${encrypted}\n` +
  `LOGIN_CARD_NO=${cardNo}\n` +
  `CARD_PASSWORD_ENC=${encrypted}\n`;

writeFileSync(ENV_PATH, readFileSync(ENV_PATH, 'utf8') + block);

console.log(`
✅ 저장 완료 (기관 ${organization})

   카드번호      ${cardNo.slice(0, 4)}********${cardNo.slice(-4)}
   카드비밀번호   RSA 암호화됨 (평문은 저장되지 않았습니다)

이제 'npm run step2' 로 내역 조회를 시도해 보세요.
`);
