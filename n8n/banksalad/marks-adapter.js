// ── n8n 어댑터: 앱에서 체크한 표시(받은 돈 · 고정비 추가) 저장 → 요약 다시 계산 → 캐시 ──
// POST /webhook/expense-marks
//   {"type":"returned","deposit":{date,time,amount,merchant},"on":true}   받은 돈 체크/해제
//   {"type":"fixed","merchant":"넷플릭스","amount":17000,"on":true}        고정비 추가/빼기(매달 반복)
//   {"type":"excluded","tx":{date,time,amount,merchant},"on":true}        지출에서 빼기/되돌리기
// 응답은 새 요약 전체 — 앱이 받자마자 화면·위젯을 바꾼다.
const req = $('표시 웹훅').first().json;
const body = (req.body && typeof req.body === 'object') ? req.body : {};

const sd = $getWorkflowStaticData('global');
const ledger = sd.ledger || { records: [] };
const res = applyMark(ledger, body);
if (res.error) return [{ json: { status: 400, body: { ok: false, error: res.error } } }];
sd.ledger = ledger;

const summary = summarizeLedger(ledger, { budget: budgetFor(ledger.budgetConfig ?? {}), inbox: sd.smsInbox || [] });
sd.cachedSummary = summary;
return [{ json: { status: 200, body: summary } }];
