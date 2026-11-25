# -*- coding: utf-8 -*-
"""deck-v3.html → deck.html (4판).

사용자 요청(2026-09-27): 처음 개요를 "김일섭의 박살난 경제 관념 되찾기 프로젝트" 테마로(처음엔 "가출한", 같은 날 사용자가 "박살난"으로 바꿈) —
올해 월별 지출을 쫙 보여주고, 위젯으로 이번 달 지출을 눈으로 확인하며 위험의식을 느끼려고 앱을 만들었다는 흐름,
위젯은 귀엽게 바탕화면과 어울리도록.

- 새 장: 표지(떨어져 박살 나는 ₩ 동전) · 박살 증거(2026년 월별 지출) · 왜 만들었나(명세서는 한 달 뒤) ·
  바탕화면과 어울리는 위젯(바탕화면 바꿔 보기 · 보통 위젯과 비교) · 그래서 되찾았나(마무리 직전, 수미상관 — '수리 중' 도장, 갈라진 동전이 붙는다)
- 뺀 장: 옛 표지(s-cover), 요구사항 한 줄(s-need) — 새 도입부와 겹쳐서

다시 만들려면: python3 build_v3.py && python3 build_v4.py && python3 build_v5.py
"""
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
s = (HERE / "deck-v3.html").read_text(encoding="utf-8")


def rep(old, new, count=1):
    global s
    if old not in s:
        raise SystemExit("anchor not found: " + old[:80])
    s = s.replace(old, new, count)


def drop_section(sec_id):
    global s
    a = s.index(f'id="{sec_id}"')
    a = s.rfind("<section", 0, a)
    b = s.index("</section>", a) + len("</section>")
    s = s[:a] + s[b:]


def insert_before_section(sec_id, html):
    global s
    a = s.index(f'id="{sec_id}"')
    a = s.rfind("<section", 0, a)
    s = s[:a] + html.strip() + "\n\n" + s[a:]


status_bar = re.search(r'<div class="hs-status">.*?</div>', s, re.S).group(0)

# 2026년 월별 지출(9/27 요약의 monthlyTotals, 충전 제외로 고친 뒤) — 9월은 27일까지
MONTHS = [(1, 3159871), (2, 2130550), (3, 5204537), (4, 3328879), (5, 4072335), (6, 4261237), (7, 5348947), (8, 3652780), (9, 2148200)]
SEP_PROJ, AVG18 = 2428703, 3894892
YEAR_SUM = sum(v for _, v in MONTHS)  # 33,307,336


def man(v):
    return f"{round(v / 10000):,}만"


CSS = r"""
<style>
/* ══ 4판 ══ 박살난 경제 관념 되찾기 프로젝트 */
/* 표지: 떨어져서 박살 나는 동전 */
#s-poster .smash{position:absolute;left:760px;top:92px;width:440px;height:500px}
#s-poster .smash svg{position:absolute;left:10px;top:60px;width:420px;height:310px;overflow:visible}
#s-poster .sm-drop{position:absolute;inset:0}
.slide.on#s-poster .sm-drop{animation:smDrop .95s linear both;animation-delay:.35s}
@keyframes smDrop{0%{transform:translateY(-380px) rotate(-16deg);animation-timing-function:cubic-bezier(.55,0,1,.45)}60%{transform:translateY(0) rotate(0);animation-timing-function:ease-out}78%{transform:translateY(-18px) rotate(2deg);animation-timing-function:ease-in}100%{transform:none}}
#s-poster .sm-shadow{position:absolute;left:120px;top:386px;width:200px;height:24px;border-radius:50%;background:rgba(10,22,51,.16);filter:blur(5px)}
.slide.on#s-poster .sm-shadow{animation:smShadow .95s linear both;animation-delay:.35s}
@keyframes smShadow{0%{transform:scale(.25);opacity:.2}60%{transform:scale(1.1);opacity:1}100%{transform:none}}
#s-poster .sm-ring{position:absolute;left:70px;top:330px;width:300px;height:70px;border-radius:50%;border:3px solid var(--blue-3);opacity:0}
.slide.on#s-poster .sm-ring{animation:smRing .9s ease-out both;animation-delay:.92s}
@keyframes smRing{from{transform:scale(.3);opacity:.9}to{transform:scale(1.5);opacity:0}}
.slide.on#s-poster .coin-l{animation:smSplit .8s cubic-bezier(.2,1.5,.4,1) both;animation-delay:.95s}
.slide.on#s-poster .coin-r{animation:smSplit .8s cubic-bezier(.2,1.5,.4,1) both;animation-delay:.95s}
@keyframes smSplit{from{transform:none}}
.slide.on#s-poster .coin-glue{stroke-dasharray:140;animation:smCrack .35s ease-out both;animation-delay:.9s}
@keyframes smCrack{from{stroke-dashoffset:140}}
.slide.on#s-poster .coin-bit{transform-box:fill-box;transform-origin:center;animation:smBit .6s cubic-bezier(.2,1.6,.4,1) both,bit 2.4s ease-in-out 2s infinite;animation-delay:1s,2s}
@keyframes smBit{from{transform:scale(0) rotate(-90deg);opacity:0}}
.slide.on#s-poster .coin-shake{animation-delay:2s}
#s-poster .sm-tag{position:absolute;left:0;right:0;top:436px;text-align:center;font:600 15px/1 var(--mono);letter-spacing:.04em;color:var(--ink-3)}
#s-poster .sm-tag b{color:var(--blue)}
#s-poster .pt-l{position:absolute;left:72px;top:118px;width:640px;display:flex;flex-direction:column;align-items:flex-start;gap:24px}
#s-poster .pt-t{margin:0;font:700 74px/1.08 var(--sans);letter-spacing:-.05em;text-wrap:balance}
#s-poster .pt-t small{display:block;margin-bottom:14px;font:600 26px/1.2 var(--sans);letter-spacing:-.02em;color:var(--ink-2)}
#s-poster .pt-sub{margin:0;font:400 21px/1.6 var(--sans);color:var(--ink-2);max-width:30ch}
#s-poster .pt-by{position:absolute;left:72px;bottom:56px;display:flex;align-items:baseline;gap:18px;font:500 14px/1 var(--sans);color:var(--ink-3)}
#s-poster .pt-by b{font:700 20px/1 var(--sans);color:var(--ink)}
.poster{position:absolute;width:420px;padding:30px 34px 0;background:#fff;border:1px solid var(--line-2);border-radius:6px;box-shadow:0 30px 60px -28px rgba(10,22,51,.45),0 2px 0 rgba(10,22,51,.04);transform:rotate(var(--rot,-3deg));font-family:var(--sans)}
.poster .tape{position:absolute;top:-14px;width:110px;height:30px;background:rgba(169,196,255,.55);box-shadow:inset 0 0 0 1px rgba(11,79,209,.12)}
.poster .tape.a{left:22px;transform:rotate(-6deg)}
.poster .tape.b{right:22px;transform:rotate(5deg)}
.poster .ps-h{font:800 78px/1 var(--display);letter-spacing:-.04em;color:var(--blue);text-align:center}
.poster .ps-h small{display:block;margin-top:6px;font:700 13px/1 var(--mono);letter-spacing:.3em;color:var(--ink-3)}
.poster .ps-ph{margin:18px auto 0;width:210px;height:150px;border:2px dashed var(--line-2);border-radius:10px;display:grid;place-items:center;background:var(--paper);overflow:hidden}
.poster .ps-ph svg{width:170px;height:130px;overflow:visible}
.poster .ps-name{margin-top:16px;text-align:center;font:800 27px/1.2 var(--sans);letter-spacing:-.03em;color:var(--ink)}
.poster dl{margin:16px 0 0;display:grid;grid-template-columns:78px 1fr;gap:9px 12px;font:500 14.5px/1.45 var(--sans);color:var(--ink-2)}
.poster dt{font:600 12px/1.9 var(--mono);color:var(--ink-3);letter-spacing:.04em}
.poster dd{margin:0}
.poster dd b{color:var(--blue);font-weight:700}
.poster .ps-tabs{margin:20px -34px 0;display:flex;border-top:2px dashed var(--line-2)}
.poster .ps-tabs span{flex:1;height:78px;border-right:1px dashed var(--line-2);writing-mode:vertical-rl;display:grid;place-items:center;font:600 11px/1 var(--sans);color:var(--ink-3);letter-spacing:.08em}
.poster .ps-tabs span:last-child{border-right:0}
.poster .ps-tabs span:nth-child(3){transform:translateY(10px) rotate(4deg);opacity:.0}
#s-poster .poster{left:780px;top:66px}
.poster .rp-h{display:flex;flex-direction:column;align-items:center;gap:8px;padding-bottom:14px;border-bottom:2px solid var(--ink)}
.poster .rp-h b{font:800 54px/1 var(--sans);letter-spacing:-.04em;color:var(--blue)}
.poster .rp-h small{font:600 11.5px/1 var(--mono);letter-spacing:.22em;color:var(--ink-3)}
.poster .rp-st{display:inline-flex;align-items:center;height:22px;padding:0 9px;border-radius:6px;background:var(--blue);color:#fff;font:700 12.5px/1 var(--sans);margin-right:6px}
.poster .rp-stub{margin:18px -34px 0;padding:12px 34px 14px;border-top:2px dashed var(--line-2);display:flex;align-items:center;justify-content:space-between;gap:14px}
.poster .rp-bar{flex:1;height:34px;background:repeating-linear-gradient(90deg,var(--ink) 0 2px,transparent 2px 4px,var(--ink) 4px 5px,transparent 5px 8px,var(--ink) 8px 11px,transparent 11px 13px)}
.poster .rp-stub span{font:600 11px/1.4 var(--mono);color:var(--ink-3);text-align:right;white-space:nowrap}
.coin-l,.coin-r{transition:transform 1.2s cubic-bezier(.2,1.4,.4,1)}
.slide.on .coin-shake{animation:coinShake 2.4s ease-in-out infinite}
@keyframes coinShake{0%,70%,100%{transform:none}74%{transform:translateX(-3px) rotate(-2deg)}78%{transform:translateX(3px) rotate(2deg)}82%{transform:translateX(-2px)}86%{transform:none}}
.slide.on .coin-bit{animation:bit 2.4s ease-in-out infinite}
@keyframes bit{0%,70%,100%{transform:none}78%{transform:translate(4px,-5px) rotate(20deg)}}
.slide.on .mend .coin-l,.slide.on .mend .coin-r{transform:none !important;transition-delay:1.9s}
.slide.on .mend .coin-shake,.slide.on .mend .coin-bit{animation:none}
.mend .coin-glue{opacity:0;transition:opacity .6s ease 2.6s}
.slide.on .mend .coin-glue{opacity:1}
.slide.on .coin-walk{animation:coinWalk 1.1s ease-in-out infinite alternate}
.slide.on .coin-leg-a{animation:legA .55s ease-in-out infinite alternate;transform-origin:88px 96px}
.slide.on .coin-leg-b{animation:legB .55s ease-in-out infinite alternate;transform-origin:102px 96px}
@keyframes coinWalk{from{transform:translateX(-10px)}to{transform:translateX(12px)}}
@keyframes legA{from{transform:rotate(18deg)}to{transform:rotate(-18deg)}}
@keyframes legB{from{transform:rotate(-18deg)}to{transform:rotate(18deg)}}
.stamp{position:absolute;padding:10px 18px;border:4px solid var(--blue);border-radius:10px;color:var(--blue);font:800 34px/1 var(--sans);letter-spacing:-.02em;transform:rotate(-12deg);background:rgba(255,255,255,.85);box-shadow:0 0 0 3px rgba(255,255,255,.85)}
.slide.on .stamp{animation:stampIn .5s cubic-bezier(.2,1.6,.4,1) both;animation-delay:var(--sd,1.4s)}
@keyframes stampIn{from{opacity:0;transform:rotate(-12deg) scale(2.2)}}

/* 박살 증거: 2026년 월별 지출 */
#s-year .yr{position:absolute;left:72px;top:230px;width:770px;height:380px;display:flex;align-items:flex-end;gap:18px;border-bottom:1px solid var(--line-2)}
#s-year .yb{position:relative;flex:1;height:100%;display:flex;flex-direction:column;justify-content:flex-end;align-items:center}
#s-year .yb .bar{position:relative;width:100%;height:var(--h);border-radius:10px 10px 3px 3px;background:#C8D2E4;transform-origin:bottom;transition:background .5s}
.slide.on#s-year .yb .bar{animation:wipeY 1s var(--ease) both;animation-delay:calc(var(--i) * 110ms + 300ms)}
#s-year .yb .v{position:absolute;left:50%;bottom:calc(var(--h) + 10px);transform:translateX(-50%);font:700 15px/1.25 var(--mono);color:var(--ink-2);white-space:nowrap;text-align:center}
.slide.on#s-year .yb .v{animation:fade .6s ease both;animation-delay:calc(var(--i) * 110ms + 900ms)}
#s-year .yb .m{position:absolute;bottom:-30px;font:600 14px/1 var(--mono);color:var(--ink-3)}
#s-year .yb.jul .bar{background:var(--ink)}
#s-year .yb.jul .v{color:var(--ink);font-size:17px}
#s-year .yb.sep .bar{background:var(--blue)}
#s-year .yb.sep .proj{position:absolute;left:0;right:0;bottom:var(--h);height:var(--ph);border:2px dashed var(--blue-3);border-bottom:0;border-radius:10px 10px 0 0}
#s-year .yb.sep .v{bottom:calc(var(--h) + var(--ph) + 10px);color:var(--blue)}
#s-year .avg{position:absolute;left:72px;width:770px;bottom:calc(110px + var(--a));border-top:2px dashed var(--ink-4)}
#s-year .avg span{position:absolute;right:0;top:-24px;font:600 13px/1 var(--mono);color:var(--ink-3);background:#fff;padding-left:8px}
#s-year .yr-r{position:absolute;left:890px;right:72px;top:236px;display:flex;flex-direction:column;gap:28px}
#s-year .yr-r .num{font-size:54px}
#s-year .yr-r .lab{margin-top:8px}
#s-year .call{position:absolute;left:588px;top:176px;display:flex;align-items:center;gap:10px;padding:10px 16px;border-radius:14px;background:var(--ink);color:#fff;font:600 16px/1.3 var(--sans);box-shadow:0 18px 30px -18px rgba(10,22,51,.6)}
#s-year .call::after{content:"";position:absolute;left:34px;bottom:-8px;width:16px;height:16px;background:var(--ink);transform:rotate(45deg)}
#s-year .yr-foot{position:absolute;left:72px;right:72px;bottom:38px;font:600 22px/1.4 var(--sans);letter-spacing:-.02em;color:var(--ink)}
#s-year .yr-foot span{color:var(--blue)}

/* 왜 만들었나: 명세서는 한 달 뒤 */
#s-why .wy{position:absolute;left:72px;right:72px;top:236px;display:flex;flex-direction:column;gap:30px}
#s-why .ln{display:grid;grid-template-columns:150px 1fr 290px;align-items:center;gap:20px}
#s-why .ln .k{font:700 18px/1.3 var(--sans);color:var(--ink)}
#s-why .ln .k span{display:block;margin-top:4px;font:500 13px/1 var(--mono);color:var(--ink-3)}
#s-why .ln .track{position:relative;height:40px}
#s-why .ln .track::before{content:"";position:absolute;left:0;top:19px;height:2px;width:var(--len);background:var(--line-2);transform-origin:left;animation:wipe var(--dur) linear both;animation-delay:var(--dl)}
#s-why .ln .dot{position:absolute;left:0;top:12px;width:16px;height:16px;border-radius:50%;background:var(--ink-4);animation:whyDot var(--dur) linear both;animation-delay:var(--dl)}
#s-why .ln .t{position:absolute;top:-4px;left:calc(var(--len) / 2);transform:translateX(-50%);font:600 13px/1 var(--mono);color:var(--ink-3);white-space:nowrap}
#s-why .ln.w .dot{background:var(--blue);box-shadow:0 0 0 6px rgba(11,79,209,.15)}
#s-why .ln.w .track::before{background:var(--blue)}
#s-why .ln .card{padding:14px 18px;border-radius:14px;border:1px solid var(--line-2);background:#fff;font:600 17px/1.35 var(--sans);color:var(--ink-3);animation:pop .6s var(--ease) both;animation-delay:calc(var(--dl) + var(--dur))}
#s-why .ln .card b{display:block;margin-bottom:4px;font:500 12.5px/1 var(--mono);color:var(--ink-3)}
#s-why .ln.w .card{border-color:var(--blue);background:var(--blue-soft);color:var(--blue)}
#s-why .ln.w .card .num{font-size:30px;color:var(--blue)}
#s-why:not(.on) .ln *,#s-why:not(.on) .ln .track::before{animation:none}
@keyframes whyDot{from{left:0}to{left:calc(var(--len) - 16px)}}
#s-why .wy-q{position:absolute;left:72px;right:72px;bottom:54px;display:flex;align-items:baseline;gap:22px}
#s-why .wy-q b{font:700 38px/1.2 var(--sans);letter-spacing:-.035em}
#s-why .wy-q span{font:500 18px/1.4 var(--sans);color:var(--ink-3)}

/* 바탕화면과 어울리는 위젯 */
#s-widget .wg-l{position:absolute;left:72px;top:236px;width:600px;display:flex;flex-direction:column;gap:18px}
#s-widget .rule{display:grid;grid-template-columns:34px 1fr;gap:14px;align-items:start}
#s-widget .rule i{width:34px;height:34px;border-radius:10px;background:var(--blue-soft);color:var(--blue);display:grid;place-items:center;font:800 15px/1 var(--display);font-style:normal}
#s-widget .rule b{display:block;font:700 20px/1.3 var(--sans);letter-spacing:-.02em;color:var(--ink)}
#s-widget .rule span{font:400 15px/1.5 var(--sans);color:var(--ink-2)}
#s-widget .trick{margin-top:6px;padding:14px 16px;border-radius:14px;background:var(--paper);border:1px solid var(--line);font:400 14.5px/1.6 var(--sans);color:var(--ink-2)}
#s-widget .trick code{font:600 13px/1 var(--mono);color:var(--blue);background:#fff;border:1px solid var(--line);border-radius:6px;padding:2px 6px}
#s-widget .wg-phone{left:752px;top:62px}
#s-widget .wg-ring{position:absolute;left:52.5%;top:25.6%;width:17%;height:5.4%;border-radius:12px;box-shadow:0 0 0 2.5px #fff,0 0 0 7px rgba(11,79,209,.75);opacity:0;z-index:2}
.slide.on#s-widget .wg-ring{animation:wgRing 2.4s ease-in-out 1.2s infinite both}
@keyframes wgRing{0%{opacity:0;transform:scale(1.35)}18%,70%{opacity:1;transform:none}100%{opacity:0}}
#s-widget .wg-call{position:absolute;left:1066px;right:24px;top:222px;display:flex;flex-direction:column;gap:8px}
#s-widget .wg-call i{position:absolute;left:-44px;top:20px;width:36px;height:2px;background:var(--blue)}
#s-widget .wg-call b{font:800 28px/1 var(--display);letter-spacing:-.03em;color:var(--blue)}
#s-widget .wg-call span{font:500 14px/1.45 var(--sans);color:var(--ink-2)}
#s-widget .phone.wg-phone{position:absolute}
#s-widget .scr .wp{position:absolute;inset:0;opacity:0;transition:opacity .9s ease;z-index:0}
#s-widget .scr .wp.on{opacity:1}
#s-widget .scr .wp[data-wp="blue"]{background:radial-gradient(90% 60% at 18% 12%,#5B8CFF 0%,rgba(91,140,255,0) 60%),radial-gradient(80% 60% at 90% 88%,#061E63 0%,rgba(6,30,99,0) 65%),linear-gradient(165deg,#2D64E8 0%,#0B3AA8 55%,#072670 100%)}
#s-widget .scr .wp[data-wp="sunset"]{background:radial-gradient(70% 50% at 30% 20%,#FFD3A5 0%,rgba(255,211,165,0) 70%),linear-gradient(172deg,#FF9A8B 0%,#FF6A88 45%,#6A3093 100%)}
#s-widget .scr .wp[data-wp="forest"]{background:radial-gradient(80% 60% at 70% 15%,#A8E063 0%,rgba(168,224,99,0) 60%),linear-gradient(165deg,#3E7C59 0%,#1F4E3D 60%,#0F2A22 100%)}
#s-widget .scr .wp[data-wp="night"]{background:radial-gradient(1.5px 1.5px at 20% 30%,#fff 50%,transparent 51%),radial-gradient(1.5px 1.5px at 70% 18%,#fff 50%,transparent 51%),radial-gradient(1px 1px at 40% 60%,#fff 50%,transparent 51%),radial-gradient(1px 1px at 85% 55%,#fff 50%,transparent 51%),radial-gradient(60% 40% at 50% 100%,#2B3A7A 0%,rgba(43,58,122,0) 70%),linear-gradient(175deg,#0F1A3A 0%,#050814 100%)}
#s-widget .scr .wp[data-wp="pastel"]{background:radial-gradient(70% 55% at 25% 20%,#FFFFFF 0%,rgba(255,255,255,0) 60%),linear-gradient(160deg,#FDEBD0 0%,#F7C6D9 50%,#C9D6FF 100%)}
#s-widget .hs-status,#s-widget .hs-grid{position:relative;z-index:1}
#s-widget .hs-dots,#s-widget .hs-dock{z-index:1}
#s-widget .hs-widget{position:relative;border-radius:22%;transition:background .5s,box-shadow .5s}
#s-widget .hs-widget .mine .num{font-family:ui-rounded,"SF Pro Rounded",var(--display);font-weight:800;color:#fff;text-shadow:0 1px 3px rgba(0,0,0,.45);font-size:calc(var(--w) * .07)}
#s-widget .hs-widget .typ{display:none;flex-direction:column;align-items:flex-start;gap:4px;width:100%;padding:12%;color:#0A1633}
#s-widget .hs-widget .typ small{font:600 10px/1 var(--sans);color:#6B7693}
#s-widget .hs-widget .typ b{font:800 17px/1 var(--display);letter-spacing:-.03em}
#s-widget .hs-widget .typ b em{font:600 10px/1 var(--sans);font-style:normal;color:#6B7693;margin-left:2px}
#s-widget .hs-widget .typ i{display:block;width:100%;height:5px;border-radius:3px;background:#E3E8F2;margin-top:6px;overflow:hidden}
#s-widget .hs-widget .typ i::after{content:"";display:block;width:67%;height:100%;background:#0A1633}
#s-widget .hs-widget .typ span{font:500 9px/1 var(--mono);color:#6B7693}
#s-widget[data-style="typ"] .hs-widget{background:rgba(255,255,255,.94);box-shadow:0 8px 18px -8px rgba(0,0,0,.35)}
#s-widget[data-style="typ"] .hs-widget .typ{display:flex}
#s-widget[data-style="typ"] .hs-widget .mine{display:none}
#s-widget .wg-ctl{position:absolute;left:1030px;right:40px;top:356px;display:flex;flex-direction:column;gap:18px;align-items:stretch}
#s-widget .wg-row{display:flex;flex-direction:column;gap:6px}
#s-widget .wg-row::before{content:attr(aria-label);font:500 11px/1 var(--mono);letter-spacing:.06em;color:var(--ink-3);margin-bottom:2px}
#s-widget .wg-row button{min-height:30px;padding:6px 12px;text-align:left;border-radius:999px;border:1px solid var(--line-2);background:#fff;font:600 12.5px/1 var(--sans);color:var(--ink-2);cursor:pointer;display:inline-flex;align-items:center;gap:6px}
#s-widget .wg-row button i{width:12px;height:12px;border-radius:50%;display:inline-block}
#s-widget .wg-row button[aria-pressed="true"]{border-color:var(--blue);color:var(--blue);background:var(--blue-soft)}
#s-widget .wg-row button:focus-visible{outline:2px solid var(--blue);outline-offset:2px}
#s-widget .wg-cap{position:absolute;left:1030px;right:40px;top:236px;font:600 15px/1.5 var(--sans);color:var(--ink-2)}
#s-widget .wg-cap b{display:block;margin-bottom:6px;font:500 12px/1 var(--mono);color:var(--blue);letter-spacing:.06em}

/* 그래서 되찾았나 */
#s-return .rt-coin{position:absolute;left:70px;top:210px;width:420px;display:flex;flex-direction:column;align-items:center;gap:6px}
#s-return .rt-coin svg{width:400px;height:295px;overflow:visible}
#s-return .rt-cap{font:600 15px/1 var(--mono);color:var(--ink-3);letter-spacing:.04em}
#s-return .stamp{left:340px;top:380px;font-size:40px}
#s-return .rt-r{position:absolute;left:560px;right:72px;top:236px;display:flex;flex-direction:column;gap:22px}
#s-return .cmp{display:grid;grid-template-columns:150px 1fr;gap:14px 18px;align-items:center}
#s-return .cmp .lab{font-size:15px}
#s-return .cmp .bar{height:46px;border-radius:10px;display:flex;align-items:center;justify-content:flex-end;padding:0 14px;font:800 22px/1 var(--display);letter-spacing:-.03em;color:#fff;transform-origin:left;width:var(--w)}
.slide.on#s-return .cmp .bar{animation:wipe 1.1s var(--ease) both;animation-delay:var(--dl,.4s)}
#s-return .cmp .bar.a{background:#C8D2E4;color:var(--ink)}
#s-return .cmp .bar.b{background:var(--blue)}
#s-return .gap{display:flex;align-items:baseline;gap:14px}
#s-return .gap .num{font-size:60px;color:var(--blue)}
#s-return .rt-foot{font:500 15px/1.5 var(--sans);color:var(--ink-3)}
#s-return .rt-ans{align-self:flex-start}
</style>
"""
last = s.rfind("</style>") + len("</style>")
s = s[:last] + CSS + s[last:]

def coin(sfx):
    crack = "M99,16 L92,38 L103,52 L90,70 L100,86 L91,108"
    face = ('<circle cx="95" cy="62" r="44" fill="#0B4FD1"/><circle cx="95" cy="62" r="35" fill="none" stroke="#A9C4FF" stroke-width="3"/>'
            '<text x="95" y="77" text-anchor="middle" font-family="Manrope, sans-serif" font-weight="800" font-size="40" fill="#fff">₩</text>')
    return f"""<svg viewBox="0 0 190 140" aria-hidden="true">
  <defs>
    <clipPath id="cl{sfx}"><path d="M0,0 L99,0 L99,16 L92,38 L103,52 L90,70 L100,86 L91,108 L91,140 L0,140 Z"/></clipPath>
    <clipPath id="cr{sfx}"><path d="M190,0 L99,0 L99,16 L92,38 L103,52 L90,70 L100,86 L91,108 L91,140 L190,140 Z"/></clipPath>
  </defs>
  <g class="coin-shake">
    <g class="coin-l" style="transform:translate(-7px,3px) rotate(-7deg);transform-origin:80px 70px"><g clip-path="url(#cl{sfx})">{face}</g></g>
    <g class="coin-r" style="transform:translate(7px,-2px) rotate(6deg);transform-origin:110px 60px"><g clip-path="url(#cr{sfx})">{face}</g></g>
    <path class="coin-glue" d="{crack}" fill="none" stroke="#A9C4FF" stroke-width="3" stroke-linejoin="round"/>
    <path class="coin-bit" d="M140 30 l9 -3 l-2 9 z" fill="#0B4FD1"/>
    <path class="coin-bit" d="M44 96 l-8 4 l1 -9 z" fill="#2F6DF6" style="animation-delay:.2s"/>
    <path class="coin-bit" d="M150 92 l7 5 l-8 3 z" fill="#A9C4FF" style="animation-delay:.35s"/>
  </g>
</svg>"""


S_POSTER = f"""
<!-- 00 표지: 박살난 경제 관념 되찾기 프로젝트 -->
<section class="slide on" id="s-poster" data-title="박살난 경제 관념 되찾기 프로젝트" data-nochrome>
  <div class="pt-l">
    <div class="kicker rise">지출 위젯 개발기 · 2026.08 — 09</div>
    <h1 class="pt-t rise" style="--d:1">박살난 경제 관념<br><span class="blue">되찾기 프로젝트</span></h1>
    <p class="pt-sub rise" style="--d:2">이번 달 얼마 썼는지를 폰 화면에서 매일 마주하게 만든, 한 달의 기록</p>
    <div class="cv-chips rise" style="--d:3;display:flex;gap:10px;flex-wrap:wrap"><span class="pill">SwiftUI · WidgetKit</span><span class="pill">n8n · Railway</span><span class="pill blue">Claude Code · 15세션</span></div>
  </div>
  <div class="pt-by rise" style="--d:5"><b>김일섭</b><span>금액은 실제 데이터</span></div>
  <div class="smash" aria-hidden="true">
    <i class="sm-ring"></i><i class="sm-shadow"></i>
    <div class="sm-drop">{coin("a")}</div>
    <div class="sm-tag fade" style="--d:16">2026년 7월 · 한 달 <b>5,348,947원</b></div>
  </div>
  <aside class="notes">
    <p>안녕하세요, 김일섭입니다. 오늘 발표 제목은 <b>“박살난 경제 관념 되찾기 프로젝트”</b>입니다.</p>
    <p>오른쪽 동전처럼, 제 경제 관념은 <b>박살이 났습니다.</b> 올해 7월에는 한 달에 535만원을 썼어요. 얼마 썼는지가 눈에 안 보였거든요. 그래서 고른 수리 방법이 아이폰 위젯입니다.</p>
    <p>그래서 박살 난 경제 관념을 되찾으려고 앱을 하나 만들었습니다. 저는 개발이 처음이었고, Claude Code와 열다섯 번의 세션으로 만들었어요. 오늘 나오는 금액은 전부 제 실제 데이터입니다.</p>
  </aside>
</section>
"""

MAXV = 6000000
bars = ""
for i, (m, v) in enumerate(MONTHS):
    h = v / MAXV * 100
    cls = "jul" if m == 7 else "sep" if m == 9 else ""
    proj = '<i class="proj"></i>' if m == 9 else ""
    ph = f";--ph:{(SEP_PROJ - v) / MAXV * 380:.1f}px" if m == 9 else ""
    label = f"{man(v)}" + (f"<br><small style=\"font-weight:500;font-size:11px\">예상 {man(SEP_PROJ)}</small>" if m == 9 else "")
    bars += (f'<div class="yb {cls}" style="--i:{i};--h:{h * 3.8:.1f}px{ph}">{proj}<span class="v">{label}</span>'
             f'<i class="bar"></i><span class="m">{m}월</span></div>')

S_YEAR = f"""
<!-- 박살 증거: 2026년 월별 지출 -->
<section class="slide" id="s-year" data-title="박살 증거: 올해 월별 지출" data-act="개요" data-steps="2">
  <header class="hd"><div class="kicker rise">박살 증거 · 2026년 월별 지출</div><h2 class="h2 rise" style="--d:1">올해, 한 달에 <span class="blue">얼마</span> 썼나</h2></header>
  <div class="yr">{bars}</div>
  <div class="avg fade" style="--d:14;--a:{AVG18 / MAXV * 380:.1f}px"><span>1–8월 평균 {man(AVG18)}</span></div>
  <div class="call" data-step="1">7월 · 5,348,947원 — 박살 난 달</div>
  <div class="yr-r">
    <div class="rise" style="--d:6"><div class="num"><span data-count="{YEAR_SUM}" data-delay="900">{YEAR_SUM:,}</span><span class="u">원</span></div><div class="lab">2026년 1월 1일 – 9월 27일</div></div>
    <div class="rise" style="--d:7"><div class="num"><span data-count="{AVG18}" data-delay="1100">{AVG18:,}</span><span class="u">원</span></div><div class="lab">한 달 평균 · 1–8월</div></div>
  </div>
  <div class="yr-foot" data-step="2">문제는, 이 숫자를 <span>그달이 끝나고서야</span> 봤다는 것.</div>
  <aside class="notes">
    <p>박살 증거부터 보겠습니다. 올해 제 월별 지출입니다. 뱅크샐러드 1년치를 불러와서 이 앱이 계산한 숫자예요.</p>
    <p>1월부터 9월 27일까지 <b>3,331만원</b>, 1월부터 8월까지 한 달 평균은 <b>389만원</b>입니다.</p>
    <p>(→) 그리고 7월. <b>534만 8,947원</b>. 여기서 박살이 났습니다.</p>
    <p>(→) 그런데 진짜 문제는 금액보다, 이 숫자를 그달이 끝나고서야 봤다는 거였어요.</p>
  </aside>
</section>
"""

S_WHY = """
<!-- 왜 만들었나 -->
<section class="slide" id="s-why" data-title="왜 만들었나: 눈에 안 보여서" data-act="개요">
  <header class="hd"><div class="kicker rise">왜 만들었나</div><h2 class="h2 rise" style="--d:1">안 보이니까, <span class="blue">안 무서웠다</span></h2></header>
  <div class="wy">
    <div class="ln">
      <div class="k rise" style="--d:2">카드 명세서<span>한 달에 한 번</span></div>
      <div class="track" style="--len:100%;--dur:3.2s;--dl:.6s"><i class="dot"></i><span class="t">결제 ─ 약 한 달 뒤</span></div>
      <div class="card" style="--dur:3.2s;--dl:.6s"><b>도착했을 땐</b>이미 다 쓴 뒤</div>
    </div>
    <div class="ln">
      <div class="k rise" style="--d:3">결제 문자<span>결제할 때마다</span></div>
      <div class="track" style="--len:22%;--dur:.7s;--dl:1.2s"><i class="dot"></i></div>
      <div class="card" style="--dur:.7s;--dl:1.2s"><b>한 건씩만</b>이번 달 합계는 모른다</div>
    </div>
    <div class="ln w">
      <div class="k rise" style="--d:4">폰 화면 위젯<span>폰을 켤 때마다</span></div>
      <div class="track" style="--len:22%;--dur:.7s;--dl:2s"><i class="dot"></i></div>
      <div class="card" style="--dur:.7s;--dl:2s"><b>이번 달 지금까지</b><span class="num">1,548,200</span></div>
    </div>
  </div>
  <div class="wy-q rise" style="--d:12"><b>볼 때마다 조금 무섭게.</b><span>위험의식을 매일 느끼려고 만들었다</span></div>
  <aside class="notes">
    <p>왜 만들었는지입니다. 한 줄로 말하면, <b>안 보이니까 안 무서웠습니다.</b></p>
    <p>카드 명세서는 한 달에 한 번 옵니다. 도착했을 땐 이미 다 쓴 뒤예요. 결제 문자는 결제할 때마다 오지만 한 건씩이라, 이번 달에 합쳐서 얼마를 썼는지는 알려주지 않습니다.</p>
    <p>그래서 하루에도 몇 번씩 보는 곳, <b>폰 화면</b>에 이번 달 지금까지 쓴 돈을 띄우기로 했습니다. 볼 때마다 조금 무섭게요. 위험의식을 매일 느끼는 게 목표였습니다.</p>
  </aside>
</section>
"""

S_WIDGET = f"""
<!-- 내 아이폰에 녹아드는 숫자 하나 (실제 화면: 사용자 캡처 shots/lock.jpg) -->
<section class="slide" id="s-widget" data-title="내 아이폰에 녹아드는 숫자 하나" data-act="개요">
  <header class="hd"><div class="kicker rise">내가 원하는 디자인의 위젯 · 실제 내 폰</div><h2 class="h2 rise" style="--d:1">내 아이폰 위젯에 <span class="blue">녹아드는</span> 숫자 하나</h2></header>
  <div class="wg-l">
    <div class="rule rise" style="--d:2"><i>1</i><div><b>숫자 하나만</b><span>라벨 · “원” · 예산 막대 없이 ₩ 154.8만</span></div></div>
    <div class="rule rise" style="--d:3"><i>2</i><div><b>원래 있던 위젯처럼</b><span>옆의 하트 위젯과 크기 · 굵기를 맞춤</span></div></div>
    <div class="rule rise" style="--d:4"><i>3</i><div><b>바탕화면을 가리지 않게</b><span>배경은 투명, 글자는 흰색</span></div></div>
    <div class="rule rise" style="--d:5"><i>4</i><div><b>매일 쓰는 돈만</b><span>월세 · 관리비는 빼고</span></div></div>
    <div class="trick rise" style="--d:6">홈 화면 위젯은 완전 투명(<code>opacity 0</code>)으로 두면 iOS가 “배경 없음”으로 보고 검은 배경을 씌운다 → <code>opacity 0.001</code>로 줘서 진짜 투명하게. 실기기에서 겪고 찾은 요령.</div>
  </div>
  <div class="phone up wg-phone" style="--w:280px;--d:2"><div class="scr"><img src="shots/lock.jpg" alt="실제 아이폰 화면: 시계 아래 하트 1836 옆에 ₩ 154.8만 위젯"><i class="wg-ring"></i></div></div>
  <div class="wg-call rise" style="--d:10"><i></i><b>₩ 154.8만</b><span>이번 달 쓴 돈<br>월세 · 관리비 빼고</span></div>
  <aside class="notes">
    <p>무섭게 보여야 하지만, 매일 보는 화면이니 <b>귀엽고 제 폰에 어울리게</b> 만들고 싶었습니다. 이게 실제 제 아이폰 화면이에요.</p>
    <p>시계 아래, 하트 옆에 있는 <b>154.8만</b>이 이번 달 제가 쓴 돈입니다. 월세·관리비는 빼고 매일 쓰는 돈만 세요. 라벨도 단위도 없이 숫자 하나, 옆 위젯과 크기·굵기까지 맞춰서 원래 있던 위젯처럼 보이게 했습니다.</p>
    <p>폰을 켤 때마다 이 숫자가 보이니까, 앱을 열지 않아도 이번 달 얼마 썼는지가 눈에 들어옵니다.</p>
    <p>작은 에피소드 하나. 홈 화면 위젯은 배경을 완전 투명으로 두면 iOS가 배경이 없다고 보고 검은 배경을 씌워 버립니다. 그래서 투명도를 0.001로 줘서 진짜 투명하게 만들었어요.</p>
  </aside>
</section>
"""

S_RETURN = f"""
<!-- 그래서 되찾았나 -->
<section class="slide" id="s-return" data-title="그래서 경제 관념은 되찾았나?" data-act="마무리">
  <header class="hd"><div class="kicker rise">처음 그 동전으로 돌아가서</div><h2 class="h2 rise" style="--d:1">그래서, 경제 관념은 <span class="blue">되찾았나?</span></h2></header>
  <div class="rt-coin fade mend" style="--d:2">{coin("b")}<span class="rt-cap">7월에 박살 → 9월, 붙는 중</span></div>
  <div class="stamp" style="--sd:1.4s">수리 중</div>
  <div class="rt-r">
    <div class="cmp rise" style="--d:3">
      <span class="lab">올해 평균<br>1–8월</span><div class="bar a" style="--w:100%;--dl:.5s">{AVG18:,}</div>
      <span class="lab">9월 예상<br>27일 기준</span><div class="bar b" style="--w:{SEP_PROJ / AVG18 * 100:.1f}%;--dl:.9s">{SEP_PROJ:,}</div>
    </div>
    <div class="gap rise" style="--d:6"><div class="num">−<span data-count="{AVG18 - SEP_PROJ}" data-delay="1200">{AVG18 - SEP_PROJ:,}</span><span class="u">원</span></div><span class="lab">평균보다 적은 페이스</span></div>
    <span class="pill solid lg rt-ans rise" style="--d:7">올해 2월 다음으로 낮은 달이 될 페이스</span>
    <div class="rt-foot rise" style="--d:8">9월은 아직 진행 중 · 이달 예상은 월세 같은 고정비를 한 번만 더해서 계산</div>
  </div>
  <aside class="notes">
    <p>처음에 박살 났던 그 동전으로 돌아가 보겠습니다. 그래서 경제 관념은 되찾았을까요?</p>
    <p>올해 1월부터 8월까지 한 달 평균은 <b>389만원</b>이었습니다. 9월은 27일 기준으로 이달 예상이 <b>242만 8,703원</b>이에요. 평균보다 <b>147만원</b> 적은 페이스이고, 이대로 가면 올해 2월 다음으로 적게 쓴 달이 됩니다.</p>
    <p>아직 9월이 끝나지 않아서 다 붙었다고 하기엔 이르지만, 도장에 쓴 것처럼 <b>수리 중</b>입니다. 갈라졌던 동전도 조금 붙었죠. 매일 보는 숫자 하나의 힘이었던 것 같아요.</p>
  </aside>
</section>
"""

# 옛 표지·요구사항 장은 새 도입부와 겹쳐서 뺀다
drop_section("s-cover")
drop_section("s-need")

# 콜드 오픈: 첫 장이 아니므로 'on'을 빼고, 개요 막에 넣고, 인사는 표지로
rep('<section class="slide on" id="s-open" data-title="결제하고 몇 초 뒤" data-nochrome>',
    '<section class="slide" id="s-open" data-title="결제하고 몇 초 뒤" data-act="개요" data-nochrome>')
rep('<p>안녕하세요, 김일섭입니다. 시작하기 전에 장면 하나 보여드릴게요.</p>',
    '<p>그렇게 만든 위젯이 실제로 어떻게 움직이는지, 장면 하나로 보여드릴게요.</p>')
rep('<p>오늘 이야기는 이 <b>몇 초 사이에 무엇이 있는지</b>, 그리고 이걸 만들기까지의 한 달입니다.',
    '<p>오늘 이야기의 나머지는 이 <b>몇 초 사이에 무엇이 있는지</b>, 그리고 이걸 만들기까지의 한 달입니다.')

insert_before_section("s-open", S_POSTER + S_YEAR + S_WHY + S_WIDGET)
insert_before_section("s-end", S_RETURN)

# 마지막 장 대사: 동전으로 끝맺기
rep('<p>한 달 전에는 이 숫자 하나를 위해 카드사 로그인 정보를 맡길지 고민하고 있었습니다.</p>',
    '<p>한 달 전에는 이 숫자 하나를 위해 카드사 로그인 정보를 맡길지 고민하고 있었습니다. 지금은 매일 이 숫자를 보면서, 박살 난 경제 관념을 조금씩 붙이는 중입니다.</p>')

JS = ""  # 4판의 바탕화면 전환 동작은 5판 정리 때 실제 폰 화면으로 바꾸며 없앰
rep("\n  function svgs(s, run){", JS + "\n  function svgs(s, run){")

(HERE / "deck-v4.html").write_text(s, encoding="utf-8")  # build_v5.py가 이걸 읽어 deck.html을 만든다
print("slides:", s.count('class="slide'), "bytes:", len(s.encode("utf-8")))
