#!/usr/bin/env node
// 진단용 스크립트 (아이디/비번은 가짜 값 사용)
import crypto from 'node:crypto';
import constants from 'node:constants';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const ENV_PATH = fileURLToPath(new URL('./.env', import.meta.url));
function loadEnv() {
  const env = {};
  for (const line of readFileSync(ENV_PATH, 'utf8').split('\n')) {
    const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
    if (m) env[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
  return env;
}
const env = loadEnv();
const DOMAIN = 'https://development.codef.io';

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
    console.error(`토큰 발급 실패 (HTTP ${res.status})`, await res.text());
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
    return { status: res.status, json: JSON.parse(decodeURIComponent(text.replace(/\+/g, ' '))) };
  } catch {
    return { status: res.status, json: null, rawText: text };
  }
}

// 공식 개발가이드(계정 등록 페이지) 기준:
//   businessType: 은행/저축은행=BK, 카드=CD, 증권=ST, 보험=IS  (bank/card 같은 영단어 아님!)
//   loginType: 0=인증서, 1=아이디/패스워드  (기존 코드가 반대로 되어 있었음)
const org = process.argv[2] || '0004';
const businessType = process.argv[3] || 'BK';

const fakeAccount = {
  countryCode: 'KR',
  businessType,
  clientType: 'P',
  organization: org,
  loginType: '1',
  id: 'probe_test_id_0000',
  password: encryptRSA('ProbeTest1234!'),
  birthDate: '900101',
};

console.log(`[probe] 기관=${org} businessType=${businessType} loginType=1 로 가짜 아이디/비번 테스트 중...`);
const token = await getToken();
const { status, json, rawText } = await post('/v1/account/create', { accountList: [fakeAccount] }, token);
console.log('HTTP status:', status);
console.log(JSON.stringify(json ?? rawText, null, 2));
