// ── n8n 어댑터: 문자 1건 → 규칙으로 파싱 → (못 읽으면 AI로 넘김) → 문자 원장 → 요약 ──
const req = $('문자 웹훅').first().json;
const body = (req.body && typeof req.body === 'object') ? req.body : { text: req.body };
const text = String(body.text ?? body.message ?? '').trim();
if (!text) return [{ json: { status: 400, body: { ok: false, error: 'text가 비어 있습니다' } } }];

const cfg = $('설정값 (문자)').first().json;
const bankExcludes = String(cfg.smsBankExcludes || '').split(',').map((s) => s.trim()).filter(Boolean);
const receivedAt = new Date();
// "[테스트]"가 들어간 문자는 읽기만 하고 아무것도 저장하지 않는다(형식 점검용).
const dryRun = text.includes('[테스트]');
const cleanText = text.replace('[테스트]', '');
const ctx = smsContext(this.helpers, dryRun);

let result = parseSms(cleanText, { receivedAt, bankExcludes });
result = await ctx.resolveFx(result, (fxRates) => parseSms(cleanText, { receivedAt, bankExcludes, fxRates }));

const id = `${receivedAt.toISOString()}#${Math.random().toString(36).slice(2, 8)}`;
if (result.kind === 'ignore' && result.retryable) {
  // 현대/국민 문자인데 형식을 못 알아봄 → 다음 노드에서 AI로 보완
  ctx.logInbox({ id, receivedAt: receivedAt.toISOString(), text: text.slice(0, 1000), result: `pending-ai: ${result.reason}` });
  return [{ json: { needsAi: true, id, dryRun, text: cleanText, receivedAt: receivedAt.toISOString(), ruleReason: result.reason, aiRequest: buildAiRequest(cleanText) } }];
}

ctx.logInbox({ id, receivedAt: receivedAt.toISOString(), text: text.slice(0, 1000), result: ctx.label(result) });
return [{ json: { needsAi: false, ...ctx.finish(result) } }];
