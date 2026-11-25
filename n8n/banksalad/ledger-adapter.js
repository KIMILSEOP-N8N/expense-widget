// ── n8n 어댑터: 뱅크샐러드 원장 갱신 → (문자와 병합) 요약 → 캐시 ──
// 앱의 「뱅크샐러드 불러오기」(POST /webhook/expense-import)로 돈다. 응답은 새 요약 전체 + importResult
// (changed=false면 Gmail의 최신 내보내기 메일이 지난번과 같은 것 — 새 메일이 아직 안 왔다는 뜻).
const meta = $('zip 풀기').first().json;
const rows = $input.all().map((i) => i.json).filter((r) => r && Object.keys(r).length);
const range = parseBanksaladRange(meta.filename);
if (!range) throw new Error('파일명에서 조회 기간을 못 읽었습니다: ' + meta.filename);
const exportedAt = parseBanksaladExportedAt(meta.subject);
const { records, deposits, transfersOut, skipped } = normalizeBanksaladRows(rows);

const sd = $getWorkflowStaticData('global');
const ledger = sd.ledger || { records: [] };
const prevExportedAt = ledger.exportedAt || null;
const prevFile = ledger.lastFile || null;
// 지금까지 불러온 기간들 — 원장을 고치기 전에 읽는다(coverage가 없던 예전 원장은 lastRange·기록으로 짐작)
const prevCoverage = coverageOf(ledger);
// 뱅크샐러드 기록은 13개월(LEDGER_KEEP_DAYS) 보관 — 월별 지출용. 문자는 뱅크샐러드로 바뀌기 전까지만 필요해서 70일.
const keepFrom = new Date(Date.now() - LEDGER_KEEP_DAYS * 86400000).toISOString().slice(0, 10);
const smsKeepFrom = new Date(Date.now() - 70 * 86400000).toISOString().slice(0, 10);
// 파일 기간 안은 새 파일로 통째 교체, 기간 밖은 기존 원장 유지 (보관 기간 지난 건 정리)
ledger.records = (ledger.records || [])
  .filter((r) => (r.date < range.start || r.date > range.end) && r.date >= keepFrom)
  .concat(records);
ledger.smsRecords = (ledger.smsRecords || []).filter((r) => r.date >= smsKeepFrom);
// 들어온 돈(「받은 돈」 목록)도 같은 규칙: 기간 안은 새 파일로 교체, 기간 밖은 유지
ledger.deposits = (ledger.deposits || [])
  .filter((r) => (r.date < range.start || r.date > range.end) && r.date >= keepFrom)
  .concat(deposits);
ledger.smsDeposits = (ledger.smsDeposits || []).filter((r) => r.date >= smsKeepFrom);
// 지출로 안 센 출금 이체(카드대금·내 계좌끼리 등) — 같은 돈의 계좌 출금 문자를 거르는 데만 쓰니 문자처럼 70일
ledger.transfersOut = (ledger.transfersOut || [])
  .filter((r) => (r.date < range.start || r.date > range.end) && r.date >= smsKeepFrom)
  .concat(transfersOut);
// 문자 수집함에서 규칙이 바뀌어 이제 읽히는 것(카드대금 안내, AI가 버린 한 줄 취소 문자) — 놓친 것을 메운다
const recovered = recoverFromInbox(sd.smsInbox || []);
const sameMoney = (a, b) => a.date === b.date && a.amount === b.amount;
ledger.cardBills = (ledger.cardBills || []).filter((r) => r.date >= smsKeepFrom);
for (const b of recovered.cardBills) if (b.date >= smsKeepFrom && !ledger.cardBills.some((x) => sameMoney(x, b))) ledger.cardBills.push({ date: b.date, amount: b.amount, source: b.source });
// 가게 이름 대신 카드 주인 이름("김*섭")으로 저장된 카드 문자 — 원문을 다시 읽은 가게 이름으로 바꾼다
for (const s of ledger.smsRecords) {
  if (s.kind !== 'card' || !isMaskedName(s.merchant)) continue;
  // 해외결제(estimated)는 원화 금액이 환율 따라 달라서 외화 금액으로 맞춘다
  const fix = recovered.parsed.find((p) => p.date === s.date && p.time === s.time && !isMaskedName(p.merchant)
    && (p.estimated ? s.estimated && p.foreignAmount === s.foreignAmount : p.amount === s.amount));
  if (fix) s.merchant = fix.merchant;
}
for (const r of recovered.records) {
  if (r.date < smsKeepFrom || ledger.smsRecords.some((x) => sameMoney(x, r))) continue;
  const { id, ...rec } = r;
  ledger.smsRecords.push(rec);
  const hit = (sd.smsInbox || []).find((m) => m.id === id);
  if (hit) hit.result = 'parsed (다시 읽음)';
}
// 뱅크샐러드로 불러온 적 있는 가장 이른 날 — 월별 지출에서 일부만 있는 첫 달을 빼는 데 쓴다(coveredMonths)
ledger.coverageStart = [ledger.coverageStart || (ledger.lastRange && ledger.lastRange.start), range.start].filter(Boolean).sort()[0];
// 문자와 맞춰 볼 때 쓰는 '불러온 기간' — 마지막 파일만이 아니라 전부(10/1–10/2만 불러오자 9월 문자가 두 번 세졌던 일)
ledger.coverage = addCoverage(prevCoverage, range, exportedAt, keepFrom);
ledger.lastFile = meta.filename;
ledger.lastRange = range;
ledger.exportedAt = exportedAt;
ledger.lastSkipped = skipped;
// 예산은 앱 설정 화면에서 정한다(「예산 저장」 노드가 ledger.budgetConfig에 저장, 그 달에만 적용).
// 여기서는 저장된 설정을 건드리지 않고 이번 달 적용액만 다시 계산한다 — 달이 바뀌었으면 0.
ledger.budgetConfig = ledger.budgetConfig ?? { budget: 0, budgetMonth: null };
ledger.budget = budgetFor(ledger.budgetConfig);
ledger.updatedAt = new Date().toISOString();
sd.ledger = ledger;

const summary = summarizeLedger(ledger, { budget: ledger.budget, inbox: sd.smsInbox || [] });
sd.cachedSummary = summary;

// 앱 버튼(불러오기 웹훅)으로 시작했을 때만 다음 IF가 응답 노드로 보낸다(정기 실행이면 응답할 곳이 없음)
let viaApp = false;
try { viaApp = $('불러오기 웹훅').first() != null; } catch (e) { /* 스케줄로 시작 */ }
const importResult = {
  file: meta.filename, exportedAt, changed: exportedAt !== prevExportedAt || meta.filename !== prevFile,
  banksaladRecords: records.length, deposits: deposits.length,
};
return [{ json: { viaApp, status: 200, body: { ...summary, importResult } } }];
