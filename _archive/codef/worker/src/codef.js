/**
 * CODEF API 클라이언트 (조회 전용)
 *
 * 커넥티드아이디 발급(=RSA 암호화가 필요한 유일한 단계)은 setup/ 스크립트에서
 * 최초 1회만 수행합니다. 이 파일은 발급된 connectedId로 조회만 하므로
 * 암호화 라이브러리가 전혀 필요 없습니다.
 *
 * CODEF 통신 규약 (easycodef SDK에서 확인한 실제 동작):
 *  - 요청 바디: JSON 문자열을 URL 인코딩해서 raw body로 전송
 *  - 응답 바디: URL 인코딩된 JSON. decodeURIComponent 전에 '+' → ' ' 치환 필요
 *  - 인증: OAuth2 client_credentials, Basic 헤더
 */

const OAUTH_URL = 'https://oauth.codef.io/oauth/token';

export const DOMAINS = {
  product: 'https://api.codef.io',
  demo: 'https://development.codef.io',
  sandbox: 'https://sandbox.codef.io',
};

/** 상품 경로 */
export const PRODUCT = {
  cardList: '/v1/kr/card/p/account/card-list',
  cardApproval: '/v1/kr/card/p/account/approval-list',
  cardBilling: '/v1/kr/card/p/account/billing-list',
  bankAccountList: '/v1/kr/bank/p/account/account-list',
  bankTransaction: '/v1/kr/bank/p/account/transaction-list',
};

/** CODEF 응답 디코딩: URL 인코딩 + '+'는 공백 */
export function decodeCodefBody(text) {
  try {
    return JSON.parse(decodeURIComponent(text.replace(/\+/g, ' ')));
  } catch {
    // 이미 평문 JSON으로 오는 경우 대비
    return JSON.parse(text);
  }
}

/** 액세스 토큰 발급 (24h 유효하지만 여기서는 호출마다 캐시 사용) */
export async function getAccessToken(clientId, clientSecret) {
  const basic = btoa(`${clientId}:${clientSecret}`);
  const res = await fetch(OAUTH_URL, {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/x-www-form-urlencoded',
      Authorization: `Basic ${basic}`,
    },
    body: 'grant_type=client_credentials&scope=read',
  });
  if (!res.ok) {
    throw new Error(`CODEF 토큰 발급 실패 (HTTP ${res.status}): ${await res.text()}`);
  }
  const json = await res.json();
  if (!json.access_token) throw new Error('CODEF 토큰 응답에 access_token 없음');
  return { token: json.access_token, expiresIn: json.expires_in ?? 86400 };
}

/**
 * 상품 조회.
 * @returns {{ok: boolean, code: string, message: string, data: any}}
 */
export async function requestProduct({ domain, token, path, body }) {
  const res = await fetch(domain + path, {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: encodeURIComponent(JSON.stringify(body)),
  });

  const text = await res.text();
  if (!res.ok) {
    throw new Error(`CODEF ${path} HTTP ${res.status}: ${text.slice(0, 300)}`);
  }

  const json = decodeCodefBody(text);
  const code = json?.result?.code ?? 'UNKNOWN';
  return {
    ok: code === 'CF-00000',
    code,
    message: json?.result?.message ?? '',
    extraMessage: json?.result?.extraMessage ?? '',
    data: json?.data ?? null,
  };
}

/** data가 배열일 수도, {resTrHistoryList: [...]} 형태일 수도 있어 평탄화 */
export function toRows(data) {
  if (!data) return [];
  if (Array.isArray(data)) return data;
  for (const key of [
    'resTrHistoryList',
    'resApprovalList',
    'resCardList',
    'resAccountList',
    'list',
  ]) {
    if (Array.isArray(data[key])) return data[key];
  }
  // 객체 안의 첫 번째 배열을 사용
  for (const v of Object.values(data)) if (Array.isArray(v)) return v;
  // CODEF는 결과가 1건뿐이면 배열 없이 레코드 객체 하나만 주기도 한다
  // (실측: sandbox approval-list, resUsedDate 등 res* 필드를 직접 가진 경우)
  if (typeof data === 'object' && Object.keys(data).some((k) => k.startsWith('res'))) return [data];
  return [];
}
