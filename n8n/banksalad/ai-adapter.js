// ── n8n 어댑터: OpenAI 응답 → 코드로 검증(applyAiResult) → 문자 원장 → 요약 ──
const prev = $('문자 반영').first().json;
const res = $input.first().json;
const cfg = $('설정값 (문자)').first().json;
const bankExcludes = String(cfg.smsBankExcludes || '').split(',').map((s) => s.trim()).filter(Boolean);
const receivedAt = new Date(prev.receivedAt);
const ctx = smsContext(this.helpers, prev.dryRun);

let ai = null;
try { ai = JSON.parse(res.choices[0].message.content); } catch (e) { /* 아래에서 실패 처리 */ }

let result = ai
  ? applyAiResult(prev.text, ai, { receivedAt, bankExcludes })
  : { kind: 'ignore', reason: `AI 호출 실패(${(res.error && (res.error.message || res.error)) || '응답 형식 오류'})`.slice(0, 200) };
result = await ctx.resolveFx(result, (fxRates) => applyAiResult(prev.text, ai, { receivedAt, bankExcludes, fxRates }));

ctx.updateInbox(prev.id, result);
const out = ctx.finish(result);
out.body.ruleReason = prev.ruleReason;
if (prev.dryRun) out.body.ai = ai;
return [{ json: out }];
