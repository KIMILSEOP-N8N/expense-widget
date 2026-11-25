const m = $input.first().json;
if (!m.payload) throw new Error('뱅크샐러드 메일을 찾지 못했습니다');
const parts = [];
const walk = p => { if (!p) return; if (p.filename && p.body && p.body.attachmentId) parts.push(p); (p.parts || []).forEach(walk); };
walk(m.payload);
const zip = parts.find(p => /\.zip$/i.test(p.filename));
if (!zip) throw new Error('zip 첨부가 없습니다');
const h = Object.fromEntries((m.payload.headers || []).map(x => [x.name.toLowerCase(), x.value]));
return [{ json: { messageId: m.id, attachmentId: zip.body.attachmentId, filename: zip.filename, subject: h.subject } }];
