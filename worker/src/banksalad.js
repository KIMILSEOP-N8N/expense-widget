/**
 * 뱅크샐러드 "엑셀 내보내기"(가계부 내역 시트) 행 → 공통 지출 레코드.
 *
 * 열: 날짜(엑셀 일련번호) · 시간(하루 분수) · 타입(지출/이체) · 대분류 · 소분류 · 내용 · 금액 · 화폐 · 결제수단
 * 금액은 지출이 음수, 취소·환불이 양수로 온다.
 *
 * 타입 "이체"(계좌→페이 충전, 본인 이체 등)는 지출로 세지 않는다. 뱅크샐러드가 간편결제를 소비 단위로
 * 풀어서 "지출"로 따로 주기 때문에, 이체까지 세면 같은 돈을 두 번 센다(2026-09-24 CODEF와 대조해 확인).
 *
 * 들어온 돈(타입 "수입", 양수 "이체")은 따로 deposits로 모은다 — 앱의 「받은 돈」 목록.
 * 친구가 돌려준 돈처럼 사용자가 체크한 것만 지출에서 뺀다(aggregate.js의 '돌려받은 돈').
 */

import { categorize, isPgMerchant, FIXED_EXPENSES } from './categories.js';
import { parseDate, parseTime } from './normalize.js';

/**
 * 지출이지만 합계에서 뺄 결제. 2026-09-24 사용자 지시:
 * 페이코로 결제한 구내식당 점심은 회사 복지포인트라 본인 지출이 아니다.
 * 같은 페이코라도 무신사 등 다른 결제는 지출로 남긴다.
 */
export const BANKSALAD_EXCLUDES = [
  { paymentIncludes: '페이코', merchantIncludes: '대웅제약점', reason: '회사 복지포인트 구내식당' },
];

/**
 * 계좌에서 내 다른 지갑으로 옮긴 돈 — 뱅크샐러드가 '지출'로 주지만 소비가 아니다(2026-09-27 사용자 확인:
 * 7월이 트래블월렛 충전 119만원 때문에 659만원으로 나옴). 토스페이 충전은 그 돈으로 산 것이 '토스 간편결제'로
 * 따로 오니 세면 두 번 센다. 트래블월렛은 외화 충전(환전)이다. 문자 쪽도 페이 충전은 버린다(merge.js).
 * 결제수단이 계좌인 행만 — 카드로 산 '스타벅스_충전'(그 카드로 쓴 건 따로 안 잡힘)은 지출로 남긴다.
 * '충전'만으로 걸면 하이패스·교통카드 충전(그 돈으로 쓴 통행료는 따로 안 잡힘 = 실제 지출)까지 삼키므로
 * 페이·머니·포인트 충전과 외화 지갑만 이름으로 고른다.
 */
const BANK_CHARGE = /트래블월렛|트래블로그|(페이|머니|포인트)\s*충전/;

/**
 * 뱅크샐러드가 '이체'로 주지만 실제로는 고정 지출인 계좌 출금 — 집주인에게 보낸 월세, 관리비.
 * 2026-11-25 확인: 9월 월세는 '지출'로 왔는데 10월 월세(10/22)·관리비(10/25)는 뱅크샐러드 기록에서 빠져
 * 문자로만 잡혀 있었다(1~4월 주거/공과금이 비어 있던 것도 같은 이유로 보임). 이체 중 받는 쪽(내용)이
 * 고정비 키워드(categories.js FIXED_EXPENSES)에 걸리는 출금만 지출로 센다 — 내 계좌끼리·카드대금은 그대로 뺀다.
 */
function isFixedTransfer(row, merchant, payment) {
  if (kindOf(payment) !== 'bank' || !(-Number(row['금액']) > 0)) return false;
  if (/(내계좌이체|카드대금)/.test(clean(row['대분류']))) return false;
  const upper = merchant.normalize('NFKC').toUpperCase();
  const amount = -Number(row['금액']);
  return FIXED_EXPENSES.some((f) => f.keywords.some((k) => upper.includes(k.toUpperCase()))
    && (f.amountMin == null || amount >= f.amountMin) && (f.amountMax == null || amount <= f.amountMax));
}

/** 우리 카테고리 규칙이 '기타'로 떨어질 때 뱅크샐러드 대분류로 대신하되, 겹치는 이름은 맞춘다. */
const BANKSALAD_CATEGORY_MAP = {
  '카페/간식': '카페',
  '온라인쇼핑': '쇼핑',
  '패션/쇼핑': '쇼핑',
};

/**
 * PG 이름만 찍힌 결제(예: "NHNKCP")에 뱅크샐러드가 붙이는 대분류 중 무엇을 샀는지와 무관한 것.
 * 이런 건 '기타'로 둔다. '쇼핑'처럼 뜻이 있는 대분류는 그대로 쓴다 — 예: "KCP_결제" 환불이
 * '쇼핑'으로 오는데, 이걸 '기타'로 바꾸면 원래 구매(쇼핑)와 환불이 다른 카테고리로 갈라진다.
 */
const PG_VAGUE_CATEGORIES = ['금융', '간편결제'];

const EXCEL_EPOCH_MS = Date.UTC(1899, 11, 30);

function excelDate(v) {
  if (typeof v === 'number' && Number.isFinite(v)) {
    return new Date(EXCEL_EPOCH_MS + Math.floor(v) * 86400000).toISOString().slice(0, 10);
  }
  return parseDate(v);
}

function excelTime(v) {
  if (typeof v === 'number' && Number.isFinite(v)) {
    const minutes = Math.floor(Math.round((v % 1) * 86400) / 60);
    return `${String(Math.floor(minutes / 60)).padStart(2, '0')}:${String(minutes % 60).padStart(2, '0')}`;
  }
  return parseTime(v);
}

function kindOf(payment) {
  if (payment.includes('카드')) return 'card';
  if (payment.includes('통장') || payment.includes('예금') || payment.includes('계좌')) return 'bank';
  return 'pay';
}

const clean = (v) => String(v ?? '').trim().normalize('NFKC');

/**
 * 지출이 아닌 행 중 들어온 돈 → 「받은 돈」 목록. 사용자가 골라서 체크한다.
 * 돌려받은 돈일 수 없는 것은 버리지 않고 excludeReason을 붙인다 — 앱이 맨 아래 「숨긴 입금」에 이유와 함께
 * 보여줘서, 규칙이 틀려도 조용히 사라지지 않게(2026-09-27 카카오페이 송금이 이렇게 사라진 뒤 도입).
 * 숨길 것(2026-09-27 실제 내보내기 파일로 확인):
 *  - 대분류 '내계좌이체' — 계좌→페이 충전의 페이 쪽(내용 "김*섭")과 내 계좌끼리 옮긴 돈. 뱅크샐러드가 이렇게 표시해 준다.
 *  - 내용에 '충전'(네이버페이 "충전 내역", 페이코 "포인트 충전")
 *  - 내용 '자산 추가'(뱅크샐러드에 보증금 같은 자산을 등록한 행 — 돈이 들어온 게 아님)
 * 친구가 카카오페이로 보낸 돈은 `이체 · 대분류 이체 · 카카오페이 머니 · 이*규`로 온다 — 페이 쪽 이체도 남긴다.
 */
function depositOf(row, type, merchant, payment) {
  if (type !== '수입' && type !== '이체') return null;
  const amount = Number(row['금액']);
  if (!Number.isFinite(amount) || amount <= 0) return null;
  const date = excelDate(row['날짜']);
  if (!date) return null;
  const dep = { date, time: excelTime(row['시간']), amount, merchant, source: payment || '뱅크샐러드' };
  const reason = /자산\s*추가/.test(merchant) ? '자산 등록'
    : /충전/.test(merchant) || (/내\s*계좌/.test(clean(row['대분류'])) && kindOf(payment) !== 'bank') ? '충전'
    : /내\s*계좌/.test(`${clean(row['대분류'])} ${clean(row['소분류'])}`) ? '내 계좌끼리'
    : null;
  return reason ? { ...dep, excludeReason: reason } : dep;
}

export function normalizeBanksaladRows(rows) {
  const records = [];
  const deposits = [];
  // 지출로 세지 않은 출금 이체(카드대금·내 계좌끼리·다른 계좌로 보낸 돈) — 같은 돈의 계좌 출금 문자를 지출에서 거르는 데 쓴다(merge.js).
  // 2026-11-20: 뱅크샐러드엔 '이체 500,000원'인데 문자 "출금 500,000"이 지출로 남았다.
  const transfersOut = [];
  const skipped = { transfer: 0, excluded: 0, charge: 0, foreignCurrency: 0, invalid: 0 };
  for (const row of rows) {
    const type = clean(row['타입']);
    const currency = clean(row['화폐']) || 'KRW';
    const merchant = clean(row['내용']) || '내용 없음';
    const payment = clean(row['결제수단']);
    if (type === '이체' && currency === 'KRW' && isFixedTransfer(row, merchant, payment)) {
      // 월세·관리비 — 아래 지출 처리로 이어진다
    } else if (type !== '지출') {
      skipped.transfer++;
      const out = -Number(row['금액']);
      const outDate = excelDate(row['날짜']);
      if (type === '이체' && currency === 'KRW' && out > 0 && outDate) {
        transfersOut.push({ date: outDate, time: excelTime(row['시간']), amount: out, merchant, reason: clean(row['대분류']) || '이체' });
      }
      const dep = currency === 'KRW' ? depositOf(row, type, merchant, payment) : null;
      if (dep) deposits.push(dep);
      continue;
    }
    if (currency !== 'KRW') { skipped.foreignCurrency++; continue; }

    if (BANKSALAD_EXCLUDES.some((x) => payment.includes(x.paymentIncludes) && merchant.includes(x.merchantIncludes))) {
      skipped.excluded++;
      continue;
    }
    if (kindOf(payment) === 'bank' && BANK_CHARGE.test(merchant)) { skipped.charge++; continue; }

    const date = excelDate(row['날짜']);
    const amount = -Number(row['금액']);
    if (!date || !Number.isFinite(amount) || amount === 0) { skipped.invalid++; continue; }

    let category = categorize(merchant);
    if (category === '기타' && clean(row['대분류'])) {
      const bs = clean(row['대분류']);
      if (!(isPgMerchant(merchant) && PG_VAGUE_CATEGORIES.includes(bs))) category = BANKSALAD_CATEGORY_MAP[bs] ?? bs;
    }

    records.push({
      date,
      time: excelTime(row['시간']),
      amount,
      merchant,
      source: payment || '뱅크샐러드',
      kind: kindOf(payment),
      installment: 0,
      category,
    });
  }
  return { records, deposits, transfersOut, skipped };
}

/** "김일섭님_2026-09-01~2026-09-24.zip" → { start, end } (없으면 null) */
export function parseBanksaladRange(filename) {
  const m = String(filename ?? '').match(/(\d{4}-\d{2}-\d{2})\s*~\s*(\d{4}-\d{2}-\d{2})/);
  return m ? { start: m[1], end: m[2] } : null;
}

/** 메일 제목 "... 내보내기 데이터 (2026-09-24 19:29:24)" → "2026-09-24T19:29:24+09:00" (없으면 null) */
export function parseBanksaladExportedAt(subject) {
  const m = String(subject ?? '').match(/\((\d{4}-\d{2}-\d{2}) (\d{2}:\d{2}:\d{2})\)/);
  return m ? `${m[1]}T${m[2]}+09:00` : null;
}
