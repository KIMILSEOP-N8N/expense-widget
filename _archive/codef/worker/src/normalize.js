/**
 * CODEF 원본 응답 → 공통 지출 레코드로 정규화.
 *
 * CODEF는 기관(카드사/은행)마다 채워주는 필드가 조금씩 다릅니다.
 * 그래서 필드를 하나로 못 박지 않고 후보 목록을 순서대로 훑습니다.
 * 실제 응답에서 다른 이름이 오면 아래 배열에 한 줄만 추가하면 됩니다.
 */

/** 여러 후보 키 중 처음으로 값이 있는 것을 반환 */
function pick(row, keys) {
  for (const k of keys) {
    const v = row?.[k];
    if (v !== undefined && v !== null && String(v).trim() !== '') {
      // 은행 적요가 "ＳＫ텔레콤"처럼 전각(fullwidth) 문자로 올 때가 있다 — 실제로
      // "SK텔레콤" 키워드가 안 걸려서 고정비 "통신비"가 계속 미납으로 보이는 버그가
      // 있었다(2026-09-15). NFKC 정규화로 전각 영문·숫자를 반각으로 통일해 방지한다.
      return String(v).trim().normalize('NFKC');
    }
  }
  return '';
}

/** "1,234원" / "1234" / "-1234" → 1234 (숫자만 추출) */
export function parseAmount(raw) {
  if (raw === undefined || raw === null) return 0;
  const cleaned = String(raw).replace(/[^0-9.-]/g, '');
  if (cleaned === '' || cleaned === '-' || cleaned === '.') return 0;
  const n = Number(cleaned);
  return Number.isFinite(n) ? n : 0;
}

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

const CARD_DATE = ['resUsedDate', 'resApprovalDate', 'resTrDate', 'resDate'];
const CARD_TIME = ['resUsedTime', 'resApprovalTime', 'resTrTime', 'resTime'];
const CARD_AMOUNT = ['resUsedAmount', 'resApprovalAmount', 'resTotalAmount', 'resAmount'];
const CARD_MERCHANT = ['resMemberStoreName', 'resStoreName', 'resMerchantName', 'resUsedStoreName'];
const CARD_CANCEL = ['resCancelYN', 'resCancelYn', 'resCancelStatus'];
const CARD_CANCEL_AMOUNT = ['resCancelAmount', 'resCancelAmt'];
const CARD_INSTALLMENT = ['resInstallmentMonth', 'resInstallment'];

const BANK_DATE = ['resAccountTrDate', 'resTrDate', 'resDate'];
const BANK_TIME = ['resAccountTrTime', 'resTrTime', 'resTime'];
const BANK_OUT = ['resAccountOut', 'resAccountWithdrawal', 'resWithdrawal', 'resOutAmount'];
const BANK_DESC = ['resAccountDesc3', 'resAccountDesc1', 'resAccountDesc2', 'resAccountDesc4', 'resTrDesc'];

/**
 * 카드 승인내역 → 지출 레코드
 *
 * resCancelYN 은 Y/N 이 아니다. CODEF 개발가이드 기준:
 *   "0" 정상 / "1" 취소 / "2" 부분취소 / "3" 거절
 * 취소·거절은 실제로 돈이 나가지 않았으므로 제외하고,
 * 부분취소는 이용금액에서 취소금액을 뺀 실제 결제분만 남긴다.
 * (기관에 따라 Y/N 으로 주는 경우도 있어 그것도 함께 처리)
 */
export function normalizeCardRows(rows, sourceName) {
  const out = [];
  for (const row of rows) {
    const cancel = pick(row, CARD_CANCEL).toUpperCase();
    // 전체취소·거절·레거시 Y → 지출 아님
    if (cancel === 'Y' || cancel === '1' || cancel === '3' || cancel === 'TRUE') continue;

    let amount = parseAmount(pick(row, CARD_AMOUNT));

    // 부분취소: 이용금액은 원래 금액이라 취소분을 빼야 실제 지출이 된다.
    // (취소금액을 안 주는 기관이 있어 그때는 원금 그대로 둔다 — 과대계상이지만 누락보다 낫다)
    if (cancel === '2') {
      const canceled = parseAmount(pick(row, CARD_CANCEL_AMOUNT));
      if (canceled > 0) amount -= canceled;
    }

    if (amount <= 0) continue;

    const date = parseDate(pick(row, CARD_DATE));
    if (!date) continue;

    const installment = parseAmount(pick(row, CARD_INSTALLMENT));

    out.push({
      date,
      time: parseTime(pick(row, CARD_TIME)),
      amount,
      merchant: pick(row, CARD_MERCHANT) || '가맹점 미상',
      source: sourceName,
      kind: 'card',
      installment: installment > 1 ? installment : 0,
    });
  }
  return out;
}

/**
 * 은행 거래내역 → 출금만 지출 레코드로
 * 입금(급여, 이체 받음 등)은 지출이 아니므로 버립니다.
 */
export function normalizeBankRows(rows, sourceName, { excludePatterns = [] } = {}) {
  const out = [];
  for (const row of rows) {
    const amount = parseAmount(pick(row, BANK_OUT));
    if (amount <= 0) continue;

    const date = parseDate(pick(row, BANK_DATE));
    if (!date) continue;

    const merchant = pick(row, BANK_DESC) || '출금';
    if (excludePatterns.some((p) => merchant.includes(p))) continue;

    out.push({
      date,
      time: parseTime(pick(row, BANK_TIME)),
      amount,
      merchant,
      source: sourceName,
      kind: 'bank',
      installment: 0,
    });
  }
  return out;
}

/**
 * 카드 결제 대금이 계좌에서 빠져나가는 건은 카드 승인내역과 중복입니다.
 * 은행 레코드 중 카드사 이름이 적요에 들어간 출금을 걸러냅니다.
 */
export const DEFAULT_BANK_EXCLUDES = [
  '카드', 'CARD', '체크카드결제', '신용카드',
];
