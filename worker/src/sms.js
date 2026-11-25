/**
 * 카드·은행 결제 문자(SMS) 원문 → 공통 지출 레코드.
 *
 * 줄 번호가 아니라 "줄의 모양"(금액 꼴, 날짜 꼴, 이름 꼴)으로 읽는다. 현대카드는 2026년에만
 * 양식을 세 번 바꿨고, 날짜·시각이 아예 없는 양식도 있다(그때는 문자를 받은 시각을 쓴다).
 * 누적·잔액·잔여한도 줄을 결제액으로 읽지 않도록 주의.
 */

import { DEFAULT_BANK_EXCLUDES } from './normalize.js';

const KST_MS = 9 * 3600000;
const SUMMARY_LINE = /^(누적|잔액|잔여|한도|포인트|결제\s*예정)/;
const AMOUNT_WON = /^(-?[\d,]+)\s*원/;
const PLAIN_NUMBER = /^[\d,]+\s*원?$/;
const DATE_TIME = /(\d{1,2})\/(\d{1,2})\s*(\d{1,2}):(\d{2})/;
const ACCOUNT_LIKE = /\d+\*+\d*|\*{2,}/;
const CARD_BILL = /카드\s*대금\s*([\d,]+)\s*원/;
// 한 줄 양식: "[현대카드] 김*섭님 11/20 신세계프라퍼티코엑스몰 사용 44,700원 취소처리되었습니다"
const ONE_LINE_USE = /(\d{1,2})\/(\d{1,2})\s+(.+?)\s+사용\s+([\d,]+)\s*원/;
const FOREIGN_AMOUNT = /^(?:([A-Z]{3})\s*([\d,]+(?:\.\d+)?)|([\d,]+(?:\.\d+)?)\s*([A-Z]{3}))$/;

const pad = (n) => String(n).padStart(2, '0');
const toNumber = (s) => Number(String(s).replace(/[^\d-]/g, ''));

function kst(date) {
  const d = new Date(date.getTime() + KST_MS);
  return { year: d.getUTCFullYear(), ymd: d.toISOString().slice(0, 10), hhmm: d.toISOString().slice(11, 16) };
}

/** "09/24 12:30" → 받은 시각 기준 연도를 붙인다. 연말 문자가 연초에 오면 작년으로. */
function resolveDate(month, day, hh, mm, receivedAt) {
  const now = kst(receivedAt);
  let year = now.year;
  const candidate = Date.UTC(year, month - 1, day);
  if (candidate - Date.parse(`${now.ymd}T00:00:00Z`) > 7 * 86400000) year -= 1;
  return { date: `${year}-${pad(month)}-${pad(day)}`, time: `${pad(hh)}:${pad(mm)}` };
}

const ignore = (reason) => ({ kind: 'ignore', reason });
// 광고·안내·모르는 발신처 필터는 통과했는데 형식을 못 알아본 경우 — AI 보완 대상
const unreadable = (reason) => ({ kind: 'ignore', reason, retryable: true });

/**
 * 해외결제(원화 금액 없이 "USD 22.12")는 fxRates({USD: 1365.2})가 있으면 원화로 환산해
 * estimated 레코드로 돌려주고, 없으면 {kind:'needsFx', currency}를 돌려준다 — 호출하는 쪽이
 * 당일 환율을 조회해 다시 부른다. 실제 원화 청구액은 뱅크샐러드 내보내기 때 바로잡힌다.
 *
 * @param {string} raw 문자 원문
 * @param {{ receivedAt?: Date, bankExcludes?: string[], fxRates?: Record<string, number> }} opts
 * 국민은행 입금 문자는 {kind:'deposit', record}로 돌려준다(지출이 아니라 「받은 돈」 목록용).
 *
 * 카드대금 안내("[KB국민카드]김*섭님 12/01 카드대금 550,325원")는 {kind:'cardBill', record:{date, amount, source}} —
 * 지출이 아니라, 같은 금액의 계좌 출금 문자를 카드대금으로 알아보는 데 쓴다(merge.js).
 *
 * @returns {{kind:'record'|'deposit'|'cardBill', record:object} | {kind:'ignore', reason:string} | {kind:'needsFx', currency:string}}
 */
export function parseSms(raw, { receivedAt = new Date(), bankExcludes = [], fxRates = {} } = {}) {
  if (typeof raw !== 'string') return ignore('문자열이 아님');
  const lines = raw.normalize('NFKC').replace(/\r/g, '').split('\n')
    .map((l) => l.trim()).filter((l) => l && l !== '[Web발신]');
  if (!lines.length) return ignore('빈 문자');
  const joined = lines.join(' ');
  if (/광고/.test(joined)) return ignore('광고');
  // "[Web발신]"은 마케팅·안내 문자에도 붙는다. 결제 문자에는 안 나오는 단어가 있으면 버린다.
  const notice = joined.match(/(인증번호|예정|명세서|청구|이벤트|쿠폰|당첨|대출|한도\s*(상향|안내)|발급|배송|택배)/);
  if (notice) return ignore(`안내·마케팅(${notice[1]})`);

  // 카드대금 안내 — 결제가 아니지만, 며칠 안에 같은 금액이 계좌에서 "출금"으로 빠져나간다(받는 쪽 이름 없이).
  // 2026-11-24: KB국민카드 대금 550,325원 출금 문자가 지출로 잡혀 카드로 쓴 돈을 두 번 셌다.
  const bill = joined.match(CARD_BILL);
  if (bill && /(현대|국민|KB)/.test(joined)) {
    const source = /현대/.test(joined) ? '현대카드' : 'KB국민카드';
    return { kind: 'cardBill', record: { date: kst(receivedAt).ymd, amount: toNumber(bill[1]), source } };
  }

  const isBank = /(입금|출금)/.test(joined) && !/(승인|취소)/.test(joined);
  // 쓰는 곳(현대카드·KB국민카드·국민은행)에서 온 문자만 인정 — 다른 이름으로 "승인"을 흉내 낸 스팸 차단
  if (isBank && !/(\[KB\]|KB|국민)/.test(joined)) return ignore('등록 안 된 은행');
  if (!isBank && !/(현대|국민|KB)/.test(joined)) return ignore('등록 안 된 카드사');
  const dt = joined.match(DATE_TIME);
  const when = dt
    ? resolveDate(+dt[1], +dt[2], +dt[3], +dt[4], receivedAt)
    : { date: kst(receivedAt).ymd, time: kst(receivedAt).hhmm };
  const timeEstimated = !dt;

  return isBank
    ? parseBank(lines, joined, when, timeEstimated, bankExcludes)
    : parseCard(lines, joined, when, timeEstimated, fxRates, { date: kst(receivedAt).ymd, time: kst(receivedAt).hhmm, at: receivedAt });
}

function parseCard(lines, joined, when, timeEstimated, fxRates, received) {
  if (/거절/.test(joined)) return ignore('거절');
  const cancel = /취소/.test(joined);
  if (!cancel && !/승인/.test(joined)) return unreadable('결제 문자 아님');

  const source = /현대/.test(joined) ? '현대카드' : /(국민|KB)/.test(joined) ? 'KB국민카드' : '카드(문자)';
  // 한 줄 양식("… 11/20 가게 사용 44,700원 취소처리되었습니다") — 예전엔 AI가 읽다가 가끔 "결제 아님"으로 버렸다(2026-11-20).
  // 취소는 문자를 받은 날(취소된 날)로, 시각은 문자에 없어서 받은 시각.
  const one = joined.match(ONE_LINE_USE);
  if (one && !lines.some((l) => AMOUNT_WON.test(l))) {
    const amt = toNumber(one[4]);
    if (!amt) return ignore('금액 0');
    const merchant = one[3].replace(/^.*님\s*/, '').trim() || '가맹점 미상';
    const date = cancel ? received : resolveDate(+one[1], +one[2], 0, 0, received.at);
    return {
      kind: 'record',
      record: { date: date.date, time: received.time, amount: cancel ? -amt : amt, merchant, source, kind: 'card', installment: 0, origin: 'sms', timeEstimated: true },
    };
  }

  const amountLine = lines.find((l) => AMOUNT_WON.test(l) && !SUMMARY_LINE.test(l));
  let amount;
  let foreign = null;
  if (amountLine) {
    amount = toNumber(amountLine.match(AMOUNT_WON)[1]);
  } else {
    const fx = lines.map((l) => l.match(FOREIGN_AMOUNT)).find(Boolean);
    if (!fx) return unreadable('금액 없음');
    const currency = fx[1] || fx[4];
    const foreignAmount = Number((fx[2] || fx[3]).replace(/,/g, ''));
    const rate = Number(fxRates[currency]);
    if (!rate) return { kind: 'needsFx', currency };
    amount = Math.round(foreignAmount * rate);
    foreign = { foreignCurrency: currency, foreignAmount, fxRate: rate, estimated: true };
  }
  if (!amount) return ignore('금액 0');

  const header = (l) => /(승인|취소)/.test(l) || /^\[.*\]/.test(l) || /(현대카드|국민카드|KB카드)/.test(l);
  // 가린 카드 주인 이름 줄("김*섭"). 2026-09-25부터 오는 '현대 네이버 승인' 양식은 '님' 없이 와서 가게 이름으로 잘못 읽혔다
  const maskedName = isMaskedName;
  const merchant = lines.find((l) =>
    l !== amountLine && !header(l) && !/님$/.test(l) && !maskedName(l) && !DATE_TIME.test(l) && !SUMMARY_LINE.test(l)
    && !AMOUNT_WON.test(l) && !/^\d{4}$/.test(l) && !/^[A-Z]{3}\s*[\d.,]+$/.test(l)) || '가맹점 미상';

  const months = joined.match(/(\d{1,2})\s*개월/);
  return {
    kind: 'record',
    record: {
      ...when, amount: cancel ? -amount : amount, merchant, source, kind: 'card',
      installment: months && +months[1] > 1 ? +months[1] : 0, origin: 'sms', timeEstimated,
      ...(foreign ?? {}),
    },
  };
}

function parseBank(lines, joined, when, timeEstimated, bankExcludes) {
  const typeIdx = lines.findIndex((l) => /(입금|출금)/.test(l));
  const typeLine = lines[typeIdx];
  const deposit = /입금/.test(typeLine) && !/출금/.test(typeLine);
  // 입금은 "입금" 또는 "입금 50,000원" 줄만 인정 — "무통장 입금 안내" 같은 문구는 버린다
  if (deposit && !/^입금(\s*[\d,]+\s*원?)?$/.test(typeLine)) return ignore('입금 안내');

  const inline = typeLine.match(/(?:출금|입금)\s*([\d,]+)/);
  let amountLine = null;
  let amount = inline ? toNumber(inline[1]) : 0;
  if (!amount) {
    amountLine = lines.slice(typeIdx + 1).find((l) => PLAIN_NUMBER.test(l) && !SUMMARY_LINE.test(l))
      ?? lines.find((l) => PLAIN_NUMBER.test(l) && !SUMMARY_LINE.test(l) && !ACCOUNT_LIKE.test(l));
    amount = amountLine ? toNumber(amountLine) : 0;
  }
  if (!amount) return unreadable('금액 없음');

  const merchant = lines.find((l, i) =>
    i !== typeIdx && l !== amountLine && !/^\[/.test(l) && !DATE_TIME.test(l) && !ACCOUNT_LIKE.test(l)
    && !SUMMARY_LINE.test(l) && !PLAIN_NUMBER.test(l) && !/님$/.test(l) && !/(국민은행|KB국민)$/.test(l))
    || typeLine.replace(/[\d,]+\s*원?/, '').trim() || (deposit ? '입금' : '출금');

  if (deposit) {
    // 받은 돈: 지출이 아니라 「받은 돈」 목록으로 — 사용자가 체크한 것만 지출에서 뺀다.
    // 본인 이름(설정한 제외 이름)으로 들어온 건 내 계좌끼리 옮긴 돈 — 「숨긴 입금」으로(excludeReason)
    const own = bankExcludes.filter(Boolean).some((p) => merchant.includes(p));
    return {
      kind: 'deposit',
      record: { ...when, amount, merchant, source: '국민은행', origin: 'sms', timeEstimated, ...(own ? { excludeReason: '내 계좌끼리' } : {}) },
    };
  }

  const excludes = [...DEFAULT_BANK_EXCLUDES, ...bankExcludes].filter(Boolean);
  if (excludes.some((p) => merchant.includes(p))) return ignore(`제외 패턴(${merchant})`);

  return {
    kind: 'record',
    record: { ...when, amount, merchant, source: '국민은행', kind: 'bank', installment: 0, origin: 'sms', timeEstimated },
  };
}

// ── 규칙이 못 읽은 문자만 AI(OpenAI)로 보완 ──
// AI는 필드만 뽑고, 카드사/은행 구분·제외 규칙·금액 검증은 여기 코드가 한다.

export const AI_MODEL = 'gpt-4o-mini';

const AI_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['is_payment', 'direction', 'amount_krw', 'foreign_currency', 'foreign_amount', 'merchant', 'month', 'day', 'hour', 'minute', 'installment_months'],
  properties: {
    is_payment: { type: 'boolean' },
    direction: { type: 'string', enum: ['approval', 'cancel', 'withdrawal', 'deposit', 'other'] },
    amount_krw: { type: ['integer', 'null'] },
    foreign_currency: { type: ['string', 'null'] },
    foreign_amount: { type: ['number', 'null'] },
    merchant: { type: ['string', 'null'] },
    month: { type: ['integer', 'null'] },
    day: { type: ['integer', 'null'] },
    hour: { type: ['integer', 'null'] },
    minute: { type: ['integer', 'null'] },
    installment_months: { type: ['integer', 'null'] },
  },
};

/** OpenAI Chat Completions 요청 본문 */
export function buildAiRequest(text) {
  return {
    model: AI_MODEL,
    temperature: 0,
    messages: [
      { role: 'system', content: [
        '너는 한국 카드사·은행의 결제 알림 문자에서 값을 뽑는다. 문자에 없는 값은 추측하지 말고 null.',
        'amount_krw는 이번 결제(또는 출금) 금액이다. 누적·잔액·잔여한도·포인트 금액이 아니다.',
        '원화 금액이 없고 USD 같은 외화만 있으면 amount_krw는 null, foreign_currency/foreign_amount를 채운다.',
        'direction: 카드 승인=approval, 승인취소=cancel, 계좌 출금=withdrawal, 입금=deposit, 그 외=other.',
        'merchant는 가맹점 또는 출금 적요를 문자에 적힌 그대로. month/day/hour/minute는 문자에 적힌 결제 시각.',
      ].join('\n') },
      { role: 'user', content: text },
    ],
    response_format: { type: 'json_schema', json_schema: { name: 'payment_sms', strict: true, schema: AI_SCHEMA } },
  };
}

/**
 * AI 응답 → parseSms와 같은 모양의 결과. AI가 금액을 지어내지 못하도록 문자에 실제로 있는 숫자인지 확인한다.
 * @returns {{kind:'record', record}|{kind:'ignore', reason}|{kind:'needsFx', currency}}
 */
export function applyAiResult(raw, ai, { receivedAt = new Date(), bankExcludes = [], fxRates = {} } = {}) {
  if (!ai || typeof ai !== 'object') return ignore('AI 응답 없음');
  const text = String(raw ?? '').normalize('NFKC');
  const digits = text.replace(/[,\s]/g, '');
  if (!ai.is_payment || !['approval', 'cancel', 'withdrawal'].includes(ai.direction)) return ignore(`AI: 결제 아님(${ai.direction})`);

  let amount;
  let foreign = null;
  if (Number.isInteger(ai.amount_krw) && ai.amount_krw > 0) {
    if (ai.amount_krw > 20000000) return ignore('AI: 금액 비정상');
    if (!digits.includes(String(ai.amount_krw))) return ignore('AI: 문자에 없는 금액');
    amount = ai.amount_krw;
  } else if (ai.foreign_currency && ai.foreign_amount > 0) {
    const currency = String(ai.foreign_currency).toUpperCase();
    if (!/^[A-Z]{3}$/.test(currency) || !text.includes(currency)) return ignore('AI: 통화 불명');
    if (!digits.includes(String(ai.foreign_amount).replace(/\.0+$/, ''))) return ignore('AI: 문자에 없는 외화 금액');
    const rate = Number(fxRates[currency]);
    if (!rate) return { kind: 'needsFx', currency };
    amount = Math.round(ai.foreign_amount * rate);
    foreign = { foreignCurrency: currency, foreignAmount: ai.foreign_amount, fxRate: rate, estimated: true };
  } else {
    return ignore('AI: 금액 없음');
  }

  const valid = (v, lo, hi) => Number.isInteger(v) && v >= lo && v <= hi;
  const when = valid(ai.month, 1, 12) && valid(ai.day, 1, 31) && valid(ai.hour, 0, 23) && valid(ai.minute, 0, 59)
    ? resolveDate(ai.month, ai.day, ai.hour, ai.minute, receivedAt)
    : { date: kst(receivedAt).ymd, time: kst(receivedAt).hhmm };
  const timeEstimated = !(valid(ai.month, 1, 12) && valid(ai.hour, 0, 23));

  const merchantRaw = String(ai.merchant ?? '').normalize('NFKC').trim();
  const merchant = merchantRaw && text.includes(merchantRaw) ? merchantRaw : '가맹점 미상';

  const isBank = ai.direction === 'withdrawal';
  if (isBank) {
    const excludes = [...DEFAULT_BANK_EXCLUDES, ...bankExcludes].filter(Boolean);
    if (excludes.some((p) => merchant.includes(p))) return ignore(`제외 패턴(${merchant})`);
  }
  const source = isBank ? '국민은행' : /현대/.test(text) ? '현대카드' : /(국민|KB)/.test(text) ? 'KB국민카드' : '카드(문자)';
  const months = Number.isInteger(ai.installment_months) && ai.installment_months > 1 ? ai.installment_months : 0;

  return {
    kind: 'record',
    record: {
      ...when, amount: ai.direction === 'cancel' ? -amount : amount, merchant, source, kind: isBank ? 'bank' : 'card',
      installment: months, origin: 'sms', timeEstimated, aiParsed: true, ...(foreign ?? {}),
    },
  };
}

/**
 * 문자 수집함(staticData.smsInbox, 원문 최근 200개)에서 규칙이 바뀌어 이제는 읽히는 것을 다시 찾는다 — 불러오기 때마다 돈다.
 * - 카드대금 안내(이전엔 AI가 "결제 아님"으로 버림) → cardBills
 * - AI가 버렸던 카드 문자 중 이제 규칙으로 읽히는 것(한 줄 취소 양식 등) → records(카드만 — 계좌 쪽은 개인 설정이 필요해서 건드리지 않음)
 * - 이미 읽은 카드 문자(parsed) → parsed(가게 이름 바로잡기용 — 2026-09-25~11-24 현대카드 새 양식에서 이름 줄 "김*섭"을
 *   가게로 잘못 저장한 것을 원문으로 다시 읽어 고친다. 부르는 쪽이 같은 날짜·시각·금액인 저장분의 merchant만 바꾼다)
 * 이미 원장에 있는지는 부르는 쪽이 금액·날짜로 확인한다.
 */
export const isMaskedName = (s) => /^[가-힣A-Za-z]{1,4}\*+[가-힣A-Za-z]{0,4}(님)?$/.test(String(s ?? '').trim());

export function recoverFromInbox(inbox = []) {
  const cardBills = [];
  const records = [];
  const parsed = [];
  for (const m of inbox) {
    if (!m || typeof m.text !== 'string' || !m.receivedAt) continue;
    const text = m.text.replace('[테스트]', '');
    let r = parseSms(text, { receivedAt: new Date(m.receivedAt) });
    // 해외결제는 환율이 있어야 레코드가 나온다 — 가게 이름만 필요해서 아무 환율(1)로 읽는다(금액은 쓰지 않음, estimated)
    if (r.kind === 'needsFx') r = parseSms(text, { receivedAt: new Date(m.receivedAt), fxRates: { [r.currency]: 1 } });
    if (r.kind === 'cardBill') cardBills.push({ ...r.record, id: m.id });
    else if (r.kind === 'record' && r.record.kind === 'card' && /^(ignored: AI|pending-ai)/.test(String(m.result))) records.push({ ...r.record, id: m.id });
    else if (r.kind === 'record' && r.record.kind === 'card' && /^parsed/.test(String(m.result))) parsed.push(r.record);
  }
  return { cardBills, records, parsed };
}
