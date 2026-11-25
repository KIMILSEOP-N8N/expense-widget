/**
 * 여러 입력 경로(뱅크샐러드 엑셀·결제 문자)가 같이 쓰는 날짜·시각 파서와 은행 적요 제외 목록.
 *
 * CODEF 응답을 공통 레코드로 바꾸던 부분(normalizeCardRows/normalizeBankRows 등)은
 * 2026-09-24 CODEF 중단 후 _archive/codef/worker/src/normalize.js로 옮겼다.
 */

/** "20260826" | "2026-08-26" | "2026.08.26" → "2026-08-26" (실패 시 '') */
export function parseDate(raw) {
  if (!raw) return '';
  const digits = String(raw).replace(/\D/g, '');
  if (digits.length < 8) return '';
  const y = digits.slice(0, 4);
  const m = digits.slice(4, 6);
  const d = digits.slice(6, 8);
  if (Number(m) < 1 || Number(m) > 12 || Number(d) < 1 || Number(d) > 31) return '';
  return `${y}-${m}-${d}`;
}

/** "1231" | "12:31:00" → "12:31" (실패 시 '') */
export function parseTime(raw) {
  if (!raw) return '';
  const digits = String(raw).replace(/\D/g, '').padStart(4, '0');
  const hh = digits.slice(0, 2);
  const mm = digits.slice(2, 4);
  if (Number(hh) > 23 || Number(mm) > 59) return '';
  return `${hh}:${mm}`;
}

/**
 * 카드 결제 대금이 계좌에서 빠져나가는 건은 카드 결제와 중복이다.
 * 은행 출금 중 카드사 이름이 적요에 들어간 것을 걸러낸다(sms.js가 은행 문자에 적용).
 */
export const DEFAULT_BANK_EXCLUDES = [
  '카드', 'CARD', '체크카드결제', '신용카드',
];
