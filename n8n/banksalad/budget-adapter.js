// ── n8n 어댑터: 앱 설정 화면에서 보낸 이번 달 예산 저장 → 요약 다시 계산 → 캐시 ──
// POST /webhook/expense-budget  본문 {"budget": 1500000}  (0 = 이번 달 예산 없음)
// 보낸 달(KST)에만 적용되고 다음 달 1일에 자동으로 초기화된다(budgetConfigFromApp → budgetFor).
// 응답은 새 요약 전체 — 앱이 받자마자 화면·위젯을 바꾼다.
const req = $('예산 웹훅').first().json;
const body = (req.body && typeof req.body === 'object') ? req.body : {};
const budgetConfig = budgetConfigFromApp(body.budget);
if (budgetConfig.error) return [{ json: { status: 400, body: { ok: false, error: budgetConfig.error } } }];

const sd = $getWorkflowStaticData('global');
const ledger = sd.ledger || { records: [] };
ledger.budgetConfig = budgetConfig;
ledger.budget = budgetFor(budgetConfig);
sd.ledger = ledger;

const summary = summarizeLedger(ledger, { budget: ledger.budget, inbox: sd.smsInbox || [] });
sd.cachedSummary = summary;
return [{ json: { status: 200, body: summary } }];
