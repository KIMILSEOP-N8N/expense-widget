// ── n8n 공통: 문자 처리 (문자 반영 · AI 결과 반영 노드가 같이 씀) ──
function smsContext(helpers, dryRun) {
  const sd = $getWorkflowStaticData('global');

  // 해외결제: 당일 환율(KST 날짜 기준)을 조회해 원화로 환산. 같은 날·같은 통화는 캐시.
  async function fxRate(currency) {
    const today = new Date(Date.now() + 9 * 3600000).toISOString().slice(0, 10);
    const cacheKey = `${today}|${currency}`;
    if (sd.fxCache && sd.fxCache[cacheKey]) return sd.fxCache[cacheKey];
    const sources = [
      ['open.er-api.com', `https://open.er-api.com/v6/latest/${currency}`],
      ['frankfurter', `https://api.frankfurter.dev/v1/latest?base=${currency}&symbols=KRW`],
    ];
    for (const [name, url] of sources) {
      try {
        const res = await helpers.httpRequest({ url, json: true, timeout: 10000 });
        const rate = Number(res && res.rates && res.rates.KRW);
        if (rate > 0) {
          const hit = { rate, source: name, date: today };
          if (!dryRun) {
            sd.fxCache = Object.fromEntries(Object.entries(sd.fxCache || {}).filter(([k]) => k.startsWith(today)));
            sd.fxCache[cacheKey] = hit;
          }
          return hit;
        }
      } catch (e) { /* 다음 출처로 */ }
    }
    return null;
  }

  /** needsFx면 환율을 조회해 retry(fxRates)를 다시 부른다 */
  async function resolveFx(result, retry) {
    if (result.kind !== 'needsFx') return result;
    const fx = await fxRate(result.currency);
    if (!fx) return { kind: 'ignore', reason: `환율 조회 실패(${result.currency})` };
    const again = retry({ [result.currency]: fx.rate });
    if (again.kind === 'record') again.record.fxSource = `${fx.source} ${fx.date}`;
    return again;
  }

  const label = (r) => (r.kind === 'record' ? (r.record.aiParsed ? 'parsed-ai' : 'parsed') : r.kind === 'deposit' ? 'deposit' : r.kind === 'cardBill' ? 'card-bill' : `ignored: ${r.reason}`);

  function logInbox(entry) {
    if (dryRun) return;
    const inbox = sd.smsInbox || [];
    inbox.push(entry);
    sd.smsInbox = inbox.slice(-200);
  }

  function updateInbox(id, result) {
    if (dryRun) return;
    const hit = (sd.smsInbox || []).find((m) => m.id === id);
    if (hit) hit.result = label(result);
  }

  const key = (x) => `${x.date}|${x.time}|${x.estimated ? `${x.foreignCurrency}${x.foreignAmount}` : x.amount}|${x.merchant}|${x.source}`;

  /** 결과 → 웹훅 응답. 레코드면(테스트 모드가 아니면) 문자 원장에 넣고 요약을 다시 계산해 캐시한다. */
  function finish(result) {
    const ledger = sd.ledger || { records: [] };
    // 예산은 앱에서 정해 원장에 저장된 설정(ledger.budgetConfig)으로 — 달이 바뀌었으면 여기서도 0이 된다
    const budget = budgetFor(ledger.budgetConfig ?? {});
    if (dryRun) {
      const would = result.kind === 'record'
        ? summarizeLedger({ ...ledger, smsRecords: [...(ledger.smsRecords || []), result.record] }, { budget })
        : null;
      const notice = would ? paymentNotice(would, result.record) : result.kind === 'deposit' ? depositNotice(result.record) : undefined;
      return { status: 200, body: { ok: true, dryRun: true, result, totalIfSaved: would ? would.total : null, notice } };
    }
    if (result.kind === 'cardBill') {
      // 카드대금 안내 — 지출이 아니라, 같은 금액의 계좌 출금 문자를 카드대금으로 알아보는 데 쓴다(merge.js)
      const b = result.record;
      const keepFrom = new Date(Date.now() - 70 * 86400000).toISOString().slice(0, 10);
      const bills = (ledger.cardBills || []).filter((x) => x.date >= keepFrom);
      if (!bills.some((x) => x.date === b.date && x.amount === b.amount)) bills.push(b);
      ledger.cardBills = bills;
      sd.ledger = ledger;
      sd.cachedSummary = summarizeLedger(ledger, { budget, inbox: sd.smsInbox || [] });
      return { status: 200, body: { ok: true, parsed: true, cardBill: true, amount: b.amount } };
    }
    if (result.kind === 'deposit') {
      // 입금은 지출이 아니라 「받은 돈」 목록으로 — 체크(표시 저장)해야 지출에서 빠진다
      const d = result.record;
      const deps = ledger.smsDeposits || [];
      if (!deps.some((x) => key(x) === key(d))) deps.push(d);
      ledger.smsDeposits = deps;
      sd.ledger = ledger;
      sd.cachedSummary = summarizeLedger(ledger, { budget, inbox: sd.smsInbox || [] });
      return { status: 200, body: { ok: true, parsed: true, deposit: true, amount: d.amount, merchant: d.merchant, notice: depositNotice(d) } };
    }
    if (result.kind !== 'record') return { status: 200, body: { ok: true, parsed: false, reason: result.reason } };
    const r = result.record;
    const sms = ledger.smsRecords || [];
    if (!sms.some((x) => key(x) === key(r))) sms.push(r);
    ledger.smsRecords = sms;
    sd.ledger = ledger;
    const summary = summarizeLedger(ledger, { budget, inbox: sd.smsInbox || [] });
    sd.cachedSummary = summary;
    // notice: 단축어가 「알림 보기」로 띄우는 한 줄(오늘·이번 달 남은 돈) — 실패해도 문자 저장엔 영향 없게
    let notice;
    try { notice = paymentNotice(summary, r); } catch (e) { notice = undefined; }
    return { status: 200, body: { ok: true, parsed: true, ai: !!r.aiParsed, amount: r.amount, merchant: r.merchant, source: r.source, total: summary.total, notice } };
  }

  return { sd, resolveFx, logInbox, updateInbox, label, finish };
}
