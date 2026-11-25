const password = String($('설정값').first().json.zipPassword || '');
if (!password) throw new Error('설정값 노드의 zipPassword 칸에 뱅크샐러드 비밀번호를 입력하세요');
const att = $input.first().json;
if (!att.data) throw new Error('첨부파일을 받지 못했습니다: ' + JSON.stringify(att).slice(0, 200));
const buf = Buffer.from(att.data.replace(/-/g, '+').replace(/_/g, '/'), 'base64');

const CRC_TABLE = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
const crc32Byte = (crc, b) => (CRC_TABLE[(crc ^ b) & 0xff] ^ (crc >>> 8)) >>> 0;
function zipCryptoDecrypt(data, pw) {
  let k0 = 0x12345678, k1 = 0x23456789, k2 = 0x34567890;
  const update = (b) => { k0 = crc32Byte(k0, b); k1 = (Math.imul((k1 + (k0 & 0xff)) >>> 0, 134775813) + 1) >>> 0; k2 = crc32Byte(k2, k1 >>> 24); };
  for (const b of Buffer.from(pw, 'utf8')) update(b);
  const out = Buffer.alloc(data.length);
  for (let i = 0; i < data.length; i++) { const t = (k2 | 2) & 0xffff; const c = data[i] ^ ((Math.imul(t, t ^ 1) >>> 8) & 0xff); update(c); out[i] = c; }
  return out;
}
let eocd = -1; for (let i = buf.length - 22; i >= 0; i--) if (buf.readUInt32LE(i) === 0x06054b50) { eocd = i; break; }
if (eocd < 0) throw new Error('zip 파일이 아닙니다');
const p = buf.readUInt32LE(eocd + 16);
const flags = buf.readUInt16LE(p + 8), method = buf.readUInt16LE(p + 10), time = buf.readUInt16LE(p + 12), date = buf.readUInt16LE(p + 14);
const crc = buf.readUInt32LE(p + 16), csize = buf.readUInt32LE(p + 20), usize = buf.readUInt32LE(p + 24);
const nlen = buf.readUInt16LE(p + 28), lho = buf.readUInt32LE(p + 42);
const name = buf.slice(p + 46, p + 46 + nlen);
const lnlen = buf.readUInt16LE(lho + 26), lxlen = buf.readUInt16LE(lho + 28);
const enc = buf.slice(lho + 30 + lnlen + lxlen, lho + 30 + lnlen + lxlen + csize);
let comp;
if (flags & 1) {
  const plain = zipCryptoDecrypt(enc, password);
  const check = (flags & 0x8) ? ((time >>> 8) & 0xff) : (crc >>> 24);
  if (plain[11] !== check) throw new Error('뱅크샐러드 zip 비밀번호가 틀렸습니다');
  comp = plain.slice(12);
} else comp = enc;
const local = Buffer.alloc(30); local.writeUInt32LE(0x04034b50, 0); local.writeUInt16LE(20, 4); local.writeUInt16LE(method, 8); local.writeUInt16LE(time, 10); local.writeUInt16LE(date, 12); local.writeUInt32LE(crc, 14); local.writeUInt32LE(comp.length, 18); local.writeUInt32LE(usize, 22); local.writeUInt16LE(name.length, 26);
const cd = Buffer.alloc(46); cd.writeUInt32LE(0x02014b50, 0); cd.writeUInt16LE(20, 4); cd.writeUInt16LE(20, 6); cd.writeUInt16LE(method, 10); cd.writeUInt16LE(time, 12); cd.writeUInt16LE(date, 14); cd.writeUInt32LE(crc, 16); cd.writeUInt32LE(comp.length, 20); cd.writeUInt32LE(usize, 24); cd.writeUInt16LE(name.length, 28);
const end = Buffer.alloc(22); end.writeUInt32LE(0x06054b50, 0); end.writeUInt16LE(1, 8); end.writeUInt16LE(1, 10); end.writeUInt32LE(46 + name.length, 12); end.writeUInt32LE(30 + name.length + comp.length, 16);
const plainZip = Buffer.concat([local, name, comp, cd, name, end]);
const meta = $('첨부 정보').first().json;
return [{ json: { filename: meta.filename, subject: meta.subject }, binary: { data: await this.helpers.prepareBinaryData(plainZip, 'banksalad.zip', 'application/zip') } }];
