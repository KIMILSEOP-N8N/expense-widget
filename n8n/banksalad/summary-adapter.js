// ── n8n 어댑터: 요약 요청(GET /webhook/expense-summary) → 원장에서 그 자리에서 다시 계산 ──
// 정기 확인이 없어서, 저장해 둔 요약을 그대로 주면 자정·월초가 지나도 어제·지난달 요약이 남는다.
// 원장이 작아(100여 건) 매번 계산해도 금방이다. staticData에는 쓰지 않는다(다른 실행과 겹쳐도 안전하게).
const sd = $getWorkflowStaticData('global');
const ledger = sd.ledger;
if (!ledger) {
  return [{ json: { status: 404, body: { error: '아직 데이터가 없습니다. 뱅크샐러드에서 내보낸 뒤 앱에서 「뱅크샐러드 불러오기」를 누르세요.' } } }];
}
// ?month=2026-07 이면 그 달 전체 요약(앱의 월별 지출 → 지난 달 보기). 보관 중인 달만 된다.
const req = $('웹훅 GET').first().json;
const month = String((req.query && req.query.month) || '').trim();
if (month) {
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) return [{ json: { status: 400, body: { error: 'month는 2026-07 같은 형식이어야 합니다' } } }];
  if (!coveredMonths(ledger).includes(month)) return [{ json: { status: 404, body: { error: `${month} 데이터가 없어요` } } }];
}
const summary = summarizeLedger(ledger, { budget: budgetFor(ledger.budgetConfig ?? {}), month: month || null, inbox: sd.smsInbox || [] });
return [{ json: { status: 200, body: summary } }];
