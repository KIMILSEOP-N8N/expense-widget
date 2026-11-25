# -*- coding: utf-8 -*-
"""deck-v2.html → deck.html (3판).

2판 위에 얹는 것:
- 스토리: 콜드 오픈(결제 → 몇 초 뒤 위젯), "세 번 막혔다" 척추, 막 구분 장에 '지난 막에서 얻은 것' + 그때의 위젯 숫자,
  문자 한 통의 여정, 짝짓기, 숫자 하나가 거쳐 온 길(마무리 직전)
- 만져 보는 장: 이달 예상 슬라이더(9월 실제 데이터), 받은 돈 체크 → 합계
- 발표 도구: 방향 전환 효과, 막 단위 진행 막대(누르면 이동), 레이저(L), 화면 가리기(B), 다시 재생(R), 단축키 도움말(?)

다시 만들려면: python3 build_v3.py && python3 build_v4.py  (deck-v2.html → deck-v3.html → deck.html)
"""
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
src = (HERE / "deck-v2.html").read_text(encoding="utf-8")
s = src


def rep(old, new, count=1):
    global s
    if old not in s:
        raise SystemExit("anchor not found: " + old[:80])
    s = s.replace(old, new, count)


# 표지 폰의 상태 표시줄(시계·신호·배터리) 마크업을 그대로 빌려 쓴다
status_bar = re.search(r'<div class="hs-status">.*?</div>', s, re.S).group(0)

# ─────────────────────────────── CSS ───────────────────────────────
CSS = r"""
<style>
/* ══ 3판 ══ 전환 · 막 진행 막대 · 레이저 · 가리기 · 도움말 */
@keyframes inF{from{transform:translateX(64px) scale(.985)}}
@keyframes inB{from{transform:translateX(-64px) scale(.985)}}
@keyframes outF{to{transform:translateX(-64px) scale(.985)}}
@keyframes outB{to{transform:translateX(64px) scale(.985)}}
@keyframes wipeF{from{clip-path:inset(0 0 0 100%)}to{clip-path:inset(0 0 0 0)}}
@keyframes wipeB{from{clip-path:inset(0 100% 0 0)}to{clip-path:inset(0 0 0 0)}}
.deck[data-dir="f"] .slide.on{animation:inF .8s var(--ease) both}
.deck[data-dir="b"] .slide.on{animation:inB .8s var(--ease) both}
.deck[data-dir="f"] .slide.on.divider,.deck[data-dir="f"] .slide.on.tone-navy{animation:wipeF .95s cubic-bezier(.7,0,.2,1) both}
.deck[data-dir="b"] .slide.on.divider,.deck[data-dir="b"] .slide.on.tone-navy{animation:wipeB .95s cubic-bezier(.7,0,.2,1) both}
.slide.was-f{animation:outF .55s ease both}
.slide.was-b{animation:outB .55s ease both}

.bar .prog{display:none}
.bar .acts{position:absolute;left:0;right:0;top:-6px;height:10px;display:flex;gap:3px;z-index:2}
.bar .acts button{position:relative;flex:var(--n) 1 0;min-width:0;height:10px;padding:0;border:0;border-radius:0;background:none;cursor:pointer}
.bar .acts button:hover{background:none;border:0}
.bar .acts button::before{content:"";position:absolute;left:0;right:0;top:4px;height:3px;background:var(--line)}
.bar .acts button i{position:absolute;left:0;right:0;top:4px;height:3px;background:var(--blue);transform-origin:left center;transform:scaleX(var(--f,0));transition:transform .5s var(--ease)}
.bar .acts button:hover::before{background:var(--line-2)}
.bar .acts button span{position:absolute;left:50%;bottom:14px;transform:translate(-50%,4px);padding:6px 9px;border-radius:8px;background:var(--ink);color:#fff;font:600 12px/1 var(--sans);white-space:nowrap;opacity:0;pointer-events:none;transition:opacity .15s,transform .15s}
.bar .acts button:hover span,.bar .acts button:focus-visible span{opacity:1;transform:translate(-50%,0)}
.bar .acts button:focus-visible{outline:2px solid var(--blue);outline-offset:2px}

.laser{position:fixed;left:0;top:0;width:22px;height:22px;margin:-11px 0 0 -11px;border-radius:50%;pointer-events:none;z-index:60;opacity:0;transition:opacity .2s;background:radial-gradient(circle,#fff 0 16%,#2F6DF6 28%,rgba(11,79,209,.5) 52%,rgba(11,79,209,0) 72%)}
.laser.t{width:12px;height:12px;margin:-6px 0 0 -6px;background:radial-gradient(circle,rgba(47,109,246,.55) 0 40%,rgba(47,109,246,0) 72%)}
.lasering .laser{opacity:1}
.lasering .laser.t{opacity:.5}
.lasering .viewport,.lasering .viewport *{cursor:none !important}

.blank{position:absolute;inset:0;z-index:36;background:#fff;display:grid;place-items:center;opacity:0;pointer-events:none;transition:opacity .45s ease}
.blank.on{opacity:1;pointer-events:auto}
.blank i{width:10px;height:10px;border-radius:50%;background:var(--blue);box-shadow:0 0 0 0 rgba(11,79,209,.35);animation:breathe 2.6s ease-in-out infinite}
@keyframes breathe{50%{box-shadow:0 0 0 14px rgba(11,79,209,0);transform:scale(1.15)}}

.help[hidden]{display:none}
.help{position:absolute;inset:0;z-index:41;display:grid;place-items:center;background:rgba(246,248,252,.9);backdrop-filter:blur(6px)}
.help-c{width:min(560px,92%);background:#fff;border:1px solid var(--line);border-radius:20px;padding:26px 30px;box-shadow:0 30px 60px -30px rgba(10,22,51,.35)}
.help-c h3{margin:0 0 16px;font:700 20px/1 var(--sans)}
.help-c dl{margin:0;display:grid;grid-template-columns:120px 1fr;gap:10px 18px;font:400 15px/1.4 var(--sans);color:var(--ink-2)}
.help-c dt{display:flex;gap:6px;flex-wrap:wrap}
.help-c kbd{font:500 12px/1 var(--mono);padding:4px 7px;border-radius:6px;border:1px solid var(--line-2);color:var(--ink);background:var(--paper)}
.help-c p{margin:18px 0 0;font:400 13px/1.5 var(--sans);color:var(--ink-3)}

/* 막 구분 장: 지난 막에서 얻은 것 + 그때의 위젯 숫자 */
.dv-card{position:absolute;right:72px;top:118px;width:360px;padding:22px 24px;border-radius:18px;background:rgba(255,255,255,.1);box-shadow:inset 0 0 0 1px rgba(255,255,255,.22);backdrop-filter:blur(2px);display:flex;flex-direction:column;gap:14px;color:#fff}
.dv-card .k{font:600 12px/1 var(--mono);letter-spacing:.12em;color:rgba(255,255,255,.7)}
.dv-card .q{font:600 22px/1.4 var(--sans);letter-spacing:-.02em;text-wrap:balance}
.dv-card .hr{height:1px;background:rgba(255,255,255,.22)}
.dv-card .n{font-family:var(--display);font-weight:800;font-size:40px;letter-spacing:-.04em;line-height:1;font-variant-numeric:tabular-nums}
.dv-card .n small{font:500 14px/1 var(--sans);margin-left:4px;color:rgba(255,255,255,.72)}
.dv-card .c{font:500 13px/1.45 var(--sans);color:rgba(255,255,255,.72)}

/* ── 00 콜드 오픈 ── */
#s-open .op-l{position:absolute;left:72px;top:96px;width:640px;display:flex;flex-direction:column;gap:30px}
#s-open .op-t{margin:0;font:700 62px/1.12 var(--sans);letter-spacing:-.045em;text-wrap:balance}
#s-open .op-steps{display:flex;flex-direction:column;gap:14px}
#s-open .op-step{display:grid;grid-template-columns:92px 1fr;align-items:baseline;gap:16px;font:500 22px/1.35 var(--sans);color:var(--ink-4);transition:color .5s ease}
#s-open .op-step b{font:600 17px/1 var(--mono);color:var(--ink-4);transition:color .5s ease;font-variant-numeric:tabular-nums}
#s-open .op-step.lit{color:var(--ink)}
#s-open .op-step.lit b{color:var(--blue)}
#s-open .op-step em{font-style:normal;color:var(--blue)}
#s-open .op-pipe{position:absolute;left:72px;bottom:66px;display:flex;align-items:center;gap:8px;flex-wrap:nowrap}
#s-open .op-pipe span{display:inline-flex;align-items:center;height:36px;padding:0 14px;border-radius:999px;border:1px solid var(--line-2);background:#fff;font:500 14px/1 var(--mono);color:var(--ink-3);transition:background .35s,color .35s,border-color .35s,transform .35s var(--ease)}
#s-open .op-pipe span.lit{background:var(--blue);border-color:var(--blue);color:#fff;transform:translateY(-3px)}
#s-open .op-pipe span.done{background:var(--blue-soft);border-color:#D3E2FF;color:var(--blue)}
#s-open .op-pipe em{width:18px;height:1px;background:var(--line-2)}
#s-open .op-replay{position:absolute;left:72px;top:44px;display:inline-flex;align-items:center;gap:8px;height:34px;padding:0 14px;border-radius:999px;border:1px solid var(--line-2);background:#fff;font:500 13px/1 var(--sans);color:var(--ink-2);cursor:pointer;opacity:0;transition:opacity .4s}
#s-open .op-replay.show{opacity:1}
#s-open .op-replay:hover{border-color:var(--blue-3);color:var(--blue)}
#s-open .op-note{position:absolute;left:72px;bottom:34px;font:500 12px/1 var(--mono);color:var(--ink-4);letter-spacing:.04em}
#s-open .op-stage{position:absolute;left:820px;top:40px}
#s-open .phone{position:relative;left:0;top:0}
#s-open .op-noti{position:absolute;left:4.5%;right:4.5%;top:14.5%;z-index:4;padding:11px 12px;border-radius:20px;background:rgba(248,250,255,.94);box-shadow:0 12px 28px -12px rgba(0,0,0,.45);color:#0A1633;transform:translateY(-160%) scale(.96);opacity:0;transition:transform .75s var(--ease),opacity .4s ease}
#s-open .op-noti.in{transform:none;opacity:1}
#s-open .op-noti .nh{display:flex;align-items:center;gap:7px;font:600 10px/1 var(--sans);color:#6B7693}
#s-open .op-noti .nh i{width:16px;height:16px;border-radius:5px;background:#34C759;display:inline-block}
#s-open .op-noti .nh span{margin-left:auto;font-weight:500}
#s-open .op-noti p{margin:6px 0 0;font:500 11px/1.45 var(--sans);white-space:pre-line}
#s-open .hs-widget .num{transition:transform .4s var(--ease)}
#s-open .hs-widget.bump .num{transform:scale(1.14)}
#s-open .op-delta{position:absolute;left:50%;top:32%;transform:translate(-50%,10px);z-index:5;font:800 16px/1 var(--display);color:#fff;text-shadow:0 1px 3px rgba(0,0,0,.4);opacity:0;transition:opacity .4s,transform .8s var(--ease)}
#s-open .op-delta.in{opacity:1;transform:translate(-50%,-14px)}

/* ── 세 번 막혔다 ── */
#s-walls .wl{position:absolute;left:72px;right:72px;top:250px;display:grid;grid-template-columns:repeat(3,1fr);gap:24px}
#s-walls .wl-c{position:relative;display:flex;flex-direction:column;gap:14px;padding:26px 26px 24px;min-height:388px}
#s-walls .wl-k{display:flex;justify-content:space-between;align-items:baseline;font:600 13px/1 var(--mono);letter-spacing:.1em;color:var(--blue)}
#s-walls .wl-k span{color:var(--ink-3);letter-spacing:.04em;font-weight:500}
#s-walls .wl-p{margin:0;font:700 27px/1.3 var(--sans);letter-spacing:-.03em;text-wrap:balance}
#s-walls .wl-n{font-family:var(--display);font-weight:800;font-size:44px;letter-spacing:-.045em;color:var(--ink);line-height:1}
#s-walls .wl-n small{font:500 15px/1 var(--sans);color:var(--ink-3);margin-left:4px}
#s-walls .wl-r{margin-top:auto;padding-top:16px;border-top:1px dashed var(--line-2);display:flex;flex-direction:column;gap:8px}
#s-walls .wl-r .lab{font-size:13px;font-family:var(--mono);letter-spacing:.06em}
#s-walls .wl-r b{font:700 21px/1.35 var(--sans);letter-spacing:-.02em;color:var(--blue)}
#s-walls .wl-r p{margin:0;font:400 15px/1.5 var(--sans);color:var(--ink-2)}

/* ── 문자 한 통의 여정 ── */
#s-journey .jr{position:absolute;left:72px;right:72px;top:236px;height:150px}
#s-journey .jr svg{display:block;width:100%;height:100%;overflow:visible}
#s-journey .jr-line{stroke:#D3DBE8;stroke-width:2}
#s-journey .jr-st{fill:#fff;stroke:#D3DBE8;stroke-width:2;animation:jrPulse 7s linear infinite;animation-delay:calc(var(--i) * 1s)}
#s-journey .jr-n{font:700 13px var(--mono);fill:var(--ink-3);text-anchor:middle;animation:jrNum 7s linear infinite;animation-delay:calc(var(--i) * 1s)}
@keyframes jrNum{0%{fill:#8590AA}2%{fill:#fff}13%{fill:#fff}22%{fill:#0B4FD1}100%{fill:#0B4FD1}}
#s-journey:not(.on) .jr-n{animation-play-state:paused}
#s-journey .jr-t{font:600 16px var(--sans);fill:var(--ink);text-anchor:middle}
#s-journey .jr-s{font:500 12.5px var(--mono);fill:var(--ink-3);text-anchor:middle}
#s-journey .jr-pk{fill:var(--blue)}
@keyframes jrPulse{0%{fill:#fff;stroke:#D3DBE8}2%{fill:#0B4FD1;stroke:#0B4FD1}13%{fill:#0B4FD1;stroke:#0B4FD1}22%{fill:#EBF2FF;stroke:#A9C4FF}100%{fill:#EBF2FF;stroke:#A9C4FF}}
#s-journey:not(.on) .jr-st{animation-play-state:paused}
#s-journey .jr-b{position:absolute;left:72px;right:72px;top:420px;display:grid;grid-template-columns:1fr 60px 1fr;align-items:center;gap:0}
#s-journey .jr-raw{padding:18px 22px;border-radius:18px;background:var(--paper);border:1px solid var(--line);font:500 15.5px/1.7 var(--mono);color:var(--ink-2);white-space:pre}
#s-journey .jr-raw mark{background:none;color:inherit;border-radius:4px;padding:0 3px;transition:background .5s,color .5s}
.slide[data-cur="1"]#s-journey .jr-raw mark{background:var(--blue-soft);color:var(--blue)}
.slide[data-cur="1"]#s-journey .jr-raw mark.x{background:#F3F4F7;color:var(--ink-4);text-decoration:line-through}
#s-journey .jr-arrow{justify-self:center;color:var(--blue)}
#s-journey .jr-arrow svg{width:30px;height:30px}
#s-journey .jr-rec{padding:18px 22px;border-radius:18px;background:#fff;border:1px solid var(--line-2);font:500 15.5px/1.7 var(--mono);color:var(--ink);white-space:pre;box-shadow:0 18px 36px -26px rgba(10,22,51,.4)}
#s-journey .jr-rec .k{color:var(--ink-3)}
#s-journey .jr-rec .v{color:var(--blue);font-weight:600}

/* ── 짝짓기 ── */
#s-pair .pr{position:absolute;left:72px;right:72px;top:230px;height:400px}
#s-pair .pr-lane{position:absolute;left:0;right:0;font:600 13px/1 var(--mono);letter-spacing:.08em;color:var(--ink-3)}
#s-pair .pr-lane.a{top:0}
#s-pair .pr-lane.b{top:212px}
#s-pair .pr-axis{position:absolute;left:150px;right:0;top:186px;height:1px;background:var(--line-2)}
#s-pair .pr-day{position:absolute;top:10px;font:500 12px/1 var(--mono);color:var(--ink-3);transform:translateX(-50%)}
#s-pair .pr-exp{position:absolute;top:-12px;bottom:-6px;width:0;border-left:2px dashed var(--blue)}
#s-pair .pr-exp span{position:absolute;top:-22px;left:0;transform:translateX(-50%);font:600 12px/1 var(--mono);color:var(--blue);white-space:nowrap}
#s-pair .pc{position:absolute;width:170px;padding:12px 14px;border-radius:14px;background:#fff;border:1px solid var(--line-2);box-shadow:0 12px 26px -20px rgba(10,22,51,.4);transition:opacity .6s ease,filter .6s ease,border-color .5s,background .5s}
#s-pair .pc .m{font:600 15px/1.3 var(--sans);color:var(--ink)}
#s-pair .pc .a{margin-top:6px;font:800 21px/1 var(--display);letter-spacing:-.03em;color:var(--ink);font-variant-numeric:tabular-nums}
#s-pair .pc .d{margin-top:6px;font:500 12px/1 var(--mono);color:var(--ink-3)}
#s-pair .pc .tg{position:absolute;right:10px;top:-11px;height:22px;padding:0 9px;border-radius:999px;font:600 11.5px/22px var(--sans);opacity:0;transform:translateY(4px);transition:opacity .45s var(--ease),transform .45s var(--ease)}
#s-pair .pc.bs{top:34px}
#s-pair .pc.sm{top:246px}
#s-pair .pc.sm .tg.drop{background:#F1F3F7;color:var(--ink-3)}
#s-pair .pc.sm .tg.keep{background:var(--blue);color:#fff}
#s-pair .lk{position:absolute;top:122px;height:124px;width:0;border-left:2px solid var(--blue);transform-origin:top;transform:scaleY(0);transition:transform .7s var(--ease)}
.slide[data-cur="1"]#s-pair .lk,.slide[data-cur="2"]#s-pair .lk{transform:scaleY(1)}
.slide[data-cur="1"]#s-pair .pc.sm.pair,.slide[data-cur="2"]#s-pair .pc.sm.pair{opacity:.42;filter:grayscale(1)}
.slide[data-cur="1"]#s-pair .pc.sm.pair .tg,.slide[data-cur="2"]#s-pair .pc.sm.pair .tg{opacity:1;transform:none}
.slide[data-cur="2"]#s-pair .pc.sm.charge{opacity:.42;filter:grayscale(1)}
.slide[data-cur="2"]#s-pair .pc.sm.charge .tg,.slide[data-cur="2"]#s-pair .pc.sm.late .tg{opacity:1;transform:none}
.slide[data-cur="2"]#s-pair .pc.sm.late{border-color:var(--blue);background:var(--blue-soft)}
#s-pair .pr-note{position:absolute;left:72px;right:72px;bottom:40px;display:flex;gap:10px;flex-wrap:wrap}

/* ── 이달 예상 직접 움직여 보기 ── */
#s-projlab .pl-chart{position:absolute;left:72px;top:232px;width:760px;height:380px}
#s-projlab .pl-chart svg{display:block;width:100%;height:100%;overflow:visible}
#s-projlab .ax-t{font:500 12px var(--mono);fill:var(--ink-3)}
#s-projlab .pl-r{position:absolute;left:880px;right:72px;top:232px;display:flex;flex-direction:column;gap:22px}
#s-projlab .pl-day{display:flex;align-items:baseline;gap:10px}
#s-projlab .pl-day b{font:800 64px/1 var(--display);letter-spacing:-.05em;color:var(--ink);font-variant-numeric:tabular-nums}
#s-projlab .pl-day span{font:500 16px/1 var(--sans);color:var(--ink-3)}
#s-projlab .pl-v{display:flex;flex-direction:column;gap:6px;padding:16px 18px;border-radius:16px;border:1px solid var(--line)}
#s-projlab .pl-v .lab{font-size:13px;font-family:var(--mono);letter-spacing:.05em}
#s-projlab .pl-v .num{font-size:38px}
#s-projlab .pl-v.old .num{color:var(--ink-3)}
#s-projlab .pl-v.new{border-color:#D3E2FF;background:var(--blue-soft)}
#s-projlab .pl-v.new .num{color:var(--blue)}
#s-projlab .pl-cap{font:500 15px/1.5 var(--sans);color:var(--ink-2);min-height:46px}
#s-projlab .pl-cap b{color:var(--ink)}
#s-projlab input[type=range]{-webkit-appearance:none;appearance:none;position:absolute;left:72px;width:760px;top:640px;height:28px;background:none;cursor:pointer;margin:0}
#s-projlab input[type=range]::-webkit-slider-runnable-track{height:4px;border-radius:2px;background:linear-gradient(90deg,var(--blue) var(--p,100%),var(--line) var(--p,100%))}
#s-projlab input[type=range]::-moz-range-track{height:4px;border-radius:2px;background:var(--line)}
#s-projlab input[type=range]::-moz-range-progress{height:4px;border-radius:2px;background:var(--blue)}
#s-projlab input[type=range]::-webkit-slider-thumb{-webkit-appearance:none;width:22px;height:22px;margin-top:-9px;border-radius:50%;background:#fff;border:2px solid var(--blue);box-shadow:0 4px 10px -2px rgba(11,79,209,.45)}
#s-projlab input[type=range]::-moz-range-thumb{width:18px;height:18px;border-radius:50%;background:#fff;border:2px solid var(--blue)}
#s-projlab input[type=range]:focus-visible{outline:2px solid var(--blue);outline-offset:4px;border-radius:6px}

/* ── 받은 돈 체크 → 합계 ── */
#s-backlab .bl-list{position:absolute;left:72px;top:236px;width:520px;display:flex;flex-direction:column}
#s-backlab .bl-row{display:grid;grid-template-columns:40px 1fr auto;align-items:center;gap:12px;padding:16px 4px;border-bottom:1px solid var(--line);background:none;border-left:0;border-right:0;border-top:0;text-align:left;cursor:pointer;font:inherit}
#s-backlab .bl-row:focus-visible{outline:2px solid var(--blue);outline-offset:2px;border-radius:8px}
#s-backlab .bl-ck{width:28px;height:28px;border-radius:50%;border:2px solid var(--ink-4);display:grid;place-items:center;transition:background .3s,border-color .3s,transform .3s var(--ease)}
#s-backlab .bl-ck svg{width:16px;height:16px;color:#fff;opacity:0;transition:opacity .2s}
#s-backlab .bl-row.on .bl-ck{background:#1F9D55;border-color:#1F9D55;transform:scale(1.06)}
#s-backlab .bl-row.on .bl-ck svg{opacity:1}
#s-backlab .bl-m b{display:block;font:600 19px/1.3 var(--sans);color:var(--ink)}
#s-backlab .bl-m span{font:500 13px/1 var(--mono);color:var(--ink-3)}
#s-backlab .bl-a{font:800 22px/1 var(--display);letter-spacing:-.03em;color:var(--ink);font-variant-numeric:tabular-nums;transition:color .3s}
#s-backlab .bl-row.on .bl-a{color:#1F9D55}
#s-backlab .bl-hid{padding:14px 4px;font:600 14px/1.4 var(--sans);color:var(--ink-3);display:flex;gap:10px;align-items:center}
#s-backlab .bl-hid i{font-style:normal;font-weight:500;font-family:var(--mono);font-size:12px}
#s-backlab .bl-r{position:absolute;left:660px;right:72px;top:236px;display:flex;flex-direction:column;gap:22px}
#s-backlab .bl-tot .num{font-size:78px;transition:color .3s}
#s-backlab .bl-tot .lab{margin-top:10px}
#s-backlab .bl-ret{display:inline-flex;align-self:flex-start;align-items:center;gap:10px;height:40px;padding:0 16px;border-radius:999px;background:#E8F6EE;color:#1F9D55;font:700 17px/1 var(--sans);opacity:0;transform:translateY(8px);transition:opacity .4s,transform .5s var(--ease)}
#s-backlab .bl-ret.in{opacity:1;transform:none}
#s-backlab .bl-w{display:flex;align-items:center;gap:18px;padding:16px 18px;border-radius:18px;background:var(--paper);border:1px solid var(--line)}
#s-backlab .bl-w .ic{width:62px;height:62px;border-radius:16px;background:linear-gradient(165deg,#2D64E8,#072670);display:grid;place-items:center;color:#fff;font:800 13px/1 var(--display);letter-spacing:-.02em}
#s-backlab .bl-w .lab{font-size:14px}
#s-backlab .bl-w .num{font-size:30px}
#s-backlab .bl-hint{font:500 13px/1 var(--mono);color:var(--ink-3)}

/* ── 숫자 하나가 거쳐 온 길 ── */
#s-motif .mt{position:absolute;left:72px;right:72px;top:250px;display:grid;grid-template-columns:repeat(4,1fr);gap:22px}
#s-motif .mt::before{content:"";position:absolute;left:14px;right:14px;top:14px;height:2px;background:linear-gradient(90deg,var(--blue),var(--blue-3))}
#s-motif .mc{position:relative;display:flex;flex-direction:column;gap:12px;padding-top:44px}
#s-motif .mc::before{content:"";position:absolute;left:6px;top:6px;width:18px;height:18px;border-radius:50%;background:#fff;border:3px solid var(--blue);box-sizing:border-box}
#s-motif .mc.now::before{background:var(--blue);box-shadow:0 0 0 7px rgba(11,79,209,.14)}
#s-motif .mc .d{font:600 14px/1 var(--mono);color:var(--blue);letter-spacing:.04em}
#s-motif .mc .num{font-size:44px}
#s-motif .mc .num .u{font-size:.36em}
#s-motif .mc .w{font:700 18px/1.35 var(--sans);letter-spacing:-.02em;color:var(--ink)}
#s-motif .mc p{margin:0;font:400 15px/1.55 var(--sans);color:var(--ink-2)}
#s-motif .mc .src{align-self:flex-start}
#s-motif .mt-foot{position:absolute;left:72px;right:72px;bottom:48px;font:500 14px/1.5 var(--sans);color:var(--ink-3)}
</style>
"""

# 마지막 </style> 뒤에 붙인다(2판의 스타일 블록들 다음)
last_style_end = s.rfind("</style>") + len("</style>")
s = s[:last_style_end] + CSS + s[last_style_end:]

# ─────────────────────────────── 새 장들 ───────────────────────────────
CHECK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>'
ARROW = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 12h16M14 6l6 6-6 6"/></svg>'

S_OPEN = f"""
<!-- 00 콜드 오픈 -->
<section class="slide on" id="s-open" data-title="결제하고 몇 초 뒤" data-nochrome>
  <button type="button" class="op-replay" id="opReplay" data-interactive>↻ 다시 보기 <kbd style="font:500 11px/1 var(--mono);padding:2px 5px;border:1px solid var(--line-2);border-radius:5px">R</kbd></button>
  <div class="op-l">
    <h1 class="op-t rise">결제하고 몇 초 뒤,<br><span class="blue">홈 화면 숫자가 바뀐다</span></h1>
    <div class="op-steps">
      <div class="op-step" data-o="1"><b>14:07:02</b><span>카페에서 카드 결제 <em>14,700원</em></span></div>
      <div class="op-step" data-o="2"><b>14:07:05</b><span>카드사 문자 도착 → 아이폰 단축어가 서버로</span></div>
      <div class="op-step" data-o="3"><b>14:07:06</b><span>서버가 읽고, 원장에 넣고, 요약을 다시 계산</span></div>
      <div class="op-step" data-o="4"><b>14:07:07</b><span>위젯 숫자가 바뀐다</span></div>
    </div>
  </div>
  <div class="op-pipe" aria-label="처리 순서">
    <span data-p="1">문자</span><em></em><span data-p="2">단축어</span><em></em><span data-p="3">POST /expense-sms</span><em></em><span data-p="4">규칙 파서</span><em></em><span data-p="5">원장</span><em></em><span data-p="6">요약</span><em></em><span data-p="7">위젯</span>
  </div>
  <div class="op-stage">
    <div class="phone home up" style="--w:300px;--d:1">
      <div class="scr">
        {status_bar}
        <div class="op-noti" id="opNoti"><div class="nh"><i></i>메시지<span>지금</span></div><p>[Web발신]
[현대카드] 승인 김*섭님
14,700원 일시불 · 스타벅스</p></div>
        <div class="op-delta" id="opDelta">+14,700</div>
        <div class="hs-grid">
          <div class="hs-widget" id="opWidget"><span class="num" id="opNum">1,533,500</span></div>
          <i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i>
        </div>
        <div class="hs-dots"><i></i><i></i><i></i></div>
        <div class="hs-dock"><i></i><i></i><i></i><i></i></div>
      </div>
    </div>
  </div>
  <div class="op-note">재현 화면 · 시각과 결제는 예시, 흐름은 실제</div>
  <aside class="notes">
    <p>안녕하세요, 김일섭입니다. 시작하기 전에 장면 하나 보여드릴게요.</p>
    <p>카페에서 카드로 <b>14,700원</b>을 결제합니다. 3초쯤 뒤 카드사 문자가 오고, 아이폰 단축어가 그 문자를 제 서버로 보냅니다. 서버는 문자를 읽어서 원장에 넣고 이번 달 요약을 다시 계산하고, 홈 화면 위젯 숫자가 바뀝니다.</p>
    <p>오늘 이야기는 이 <b>몇 초 사이에 무엇이 있는지</b>, 그리고 이걸 만들기까지의 한 달입니다. (화면은 재현이고, 시각과 결제는 예시예요. 흐름은 실제와 같습니다.)</p>
  </aside>
</section>
"""

S_WALLS = f"""
<!-- 세 번 막혔다 -->
<section class="slide" id="s-walls" data-title="세 번 막혔다" data-act="개요" data-steps="3">
  <header class="hd"><div class="kicker rise">이 발표의 척추</div><h2 class="h2 rise" style="--d:1">한 달 동안 <span class="blue">세 번</span> 막혔다</h2></header>
  <div class="wl">
    <div class="wl-c node rise" style="--d:2">
      <div class="wl-k">벽<span>8월</span></div>
      <p class="wl-p">개인에게 열린 금융 API가 없다</p>
      <p class="lab" style="margin:0">오픈뱅킹·마이데이터는 법인·인가사업자 전용</p>
      <div class="wl-r" data-step="1"><span class="lab">어떻게 넘었나</span><b>스크래핑 API(CODEF)로 우회</b><p>느린 일은 서버가 미리, 화면은 완성품만</p></div>
    </div>
    <div class="wl-c node rise" style="--d:3">
      <div class="wl-k">청구서<span>9/24</span></div>
      <div class="wl-n">800,000<small>원/월</small></div>
      <p class="lab" style="margin:0">CODEF 정식 서비스 연장 비용</p>
      <div class="wl-r" data-step="2"><span class="lab">어떻게 넘었나</span><b>문자 1,500원 + 뱅크샐러드 0원</b><p>하루 만에 데이터 경로를 통째로 교체</p></div>
    </div>
    <div class="wl-c node rise" style="--d:4">
      <div class="wl-k">구멍<span>9/27</span></div>
      <p class="wl-p">친구의 송금 75,000원이 조용히 사라졌다</p>
      <p class="lab" style="margin:0">짐작으로 만든 필터가 버린 것</p>
      <div class="wl-r" data-step="3"><span class="lab">어떻게 넘었나</span><b>걸러낸 것도 버리지 않고 보여주기</b><p>필터는 틀린다, 틀려도 찾을 수 있게</p></div>
    </div>
  </div>
  <aside class="notes">
    <p>이 한 달은 세 번 막힌 이야기이기도 합니다. 먼저 문제만 보여드리고, 하나씩 어떻게 넘었는지 열어 볼게요.</p>
    <p>첫 번째는 <b>벽</b>이었습니다. 개인에게 열린 금융 API가 없었어요. (→) 그래서 스크래핑 API로 우회했고, 느린 일은 서버가 미리 하고 화면은 완성품만 받는 구조가 여기서 나왔습니다.</p>
    <p>두 번째는 <b>청구서</b>였습니다. 한 달에 80만원. (→) 문자 알림 1,500원과 무료인 뱅크샐러드 내보내기로 하루 만에 데이터 경로를 통째로 바꿨습니다.</p>
    <p>세 번째는 <b>구멍</b>이었습니다. 친구가 보낸 75,000원이 목록에서 조용히 사라졌어요. (→) 그래서 걸러낸 것도 버리지 않고 보여주기로 했습니다. 필터는 틀리니까, 틀려도 찾을 수 있게요.</p>
  </aside>
</section>
"""

# 문자 한 통의 여정 — 역 7개, 패킷은 6초 동안 끝까지 가고 1초 쉰다(역 i는 i초에 불이 들어온다)
stations = [
    ("01", "문자", "[Web발신]"),
    ("02", "단축어", "메시지 자동화"),
    ("03", "웹훅", "Bearer 토큰"),
    ("04", "규칙 파서", "못 읽으면 AI"),
    ("05", "문자 원장", "중복 제거"),
    ("06", "요약", "다시 계산"),
    ("07", "위젯", "새로고침"),
]
W, X0, X1 = 1136, 40, 1096
xs = [X0 + i * (X1 - X0) / 6 for i in range(7)]
st_svg = "".join(
    f'<circle class="jr-st" style="--i:{i}" cx="{x:.0f}" cy="40" r="15"/>'
    f'<text class="jr-n" style="--i:{i}" x="{x:.0f}" y="45">{n}</text>'
    f'<text class="jr-t" x="{x:.0f}" y="92">{t}</text>'
    f'<text class="jr-s" x="{x:.0f}" y="116">{sub}</text>'
    for i, (x, (n, t, sub)) in enumerate(zip(xs, stations))
)
S_JOURNEY = f"""
<!-- 문자 한 통의 여정 -->
<section class="slide" id="s-journey" data-title="문자 한 통의 여정" data-act="2막 · 뱅크샐러드 + 문자" data-steps="1">
  <header class="hd"><div class="kicker rise">실시간 층을 한 통으로 따라가 보기</div><h2 class="h2 rise" style="--d:1">문자 한 통의 여정</h2></header>
  <div class="jr fade" style="--d:2">
    <svg viewBox="0 0 {W} 150" role="img" aria-label="문자가 위젯까지 가는 일곱 단계">
      <line class="jr-line" x1="{X0}" y1="40" x2="{X1}" y2="40"/>
      {st_svg}
      <circle class="jr-pk" r="7" cy="0" cx="0"><animateMotion dur="7s" repeatCount="indefinite" keyPoints="0;1;1" keyTimes="0;0.86;1" calcMode="linear" path="M{X0},40 H{X1}"/></circle>
    </svg>
  </div>
  <div class="jr-b">
    <div class="jr-raw rise" style="--d:4">[Web발신]
[현대카드]-승인
김*섭님
<mark>1,500원</mark>(일시불)
<mark>마노핀익스프레스신림</mark>
<mark class="x">누적:354,220원</mark></div>
    <div class="jr-arrow rise" style="--d:5">{ARROW}</div>
    <div class="jr-rec" data-step="1"><span class="k">{{</span>
  <span class="k">"amount":</span> <span class="v">1500</span>,
  <span class="k">"merchant":</span> <span class="v">"마노핀익스프레스신림"</span>,
  <span class="k">"source":</span> <span class="v">"현대카드"</span>,
  <span class="k">"timeEstimated":</span> <span class="v">true</span>  <span class="k">// 날짜 없는 양식
}}</span></div>
  </div>
  <aside class="notes">
    <p>실시간 층을 문자 한 통으로 따라가 보겠습니다. 문자가 오면 아이폰 단축어가 받아서, 토큰을 붙여 서버 웹훅으로 보냅니다. 서버의 규칙 파서가 읽고, 못 읽으면 그때만 AI에게 넘깁니다. 읽은 결과는 문자 원장에 중복 없이 들어가고, 요약을 다시 계산해서 위젯이 새로고침됩니다.</p>
    <p>아래 문자는 공개된 실제 현대카드 양식입니다. 날짜와 시각이 없어요. (→) 파서는 금액 꼴인 줄에서 1,500원을, 이름 꼴인 줄에서 가게를 뽑고, <b>누적 줄은 결제액으로 읽지 않습니다</b>. 날짜가 없으니 문자를 받은 시각을 쓰고, 그렇다는 표시를 남깁니다.</p>
  </aside>
</section>
"""

S_PAIR = """
<!-- 짝짓기 -->
<section class="slide" id="s-pair" data-title="짝짓기" data-act="2막 · 뱅크샐러드 + 문자" data-steps="2">
  <header class="hd"><div class="kicker rise">merge.js가 하는 일을 장면으로</div><h2 class="h2 rise" style="--d:1">같은 돈을 <span class="blue">두 번 세지 않는</span> 짝짓기</h2></header>
  <div class="pr">
    <div class="pr-lane a fade" style="--d:2">뱅크샐러드<br>(정답)</div>
    <div class="pr-lane b fade" style="--d:2">결제 문자</div>
    <div class="pr-axis fade" style="--d:2"></div>
    <div class="pr-day fade" style="--d:3;left:230px">9/22</div>
    <div class="pr-day fade" style="--d:3;left:420px">9/23</div>
    <div class="pr-day fade" style="--d:3;left:610px">9/24</div>
    <div class="pr-day fade" style="--d:3;left:800px">9/25</div>
    <div class="pr-day fade" style="--d:3;left:990px">9/26</div>
    <div class="pr-exp fade" style="--d:5;left:900px"><span>내보낸 시각 9/25 20:00</span></div>

    <div class="pc bs rise" style="--d:4;left:150px"><div class="m">쿠팡</div><div class="a">27,600</div><div class="d">9/22 · 카드</div></div>
    <div class="lk" style="left:235px"></div>
    <div class="pc sm pair rise" style="--d:6;left:160px"><span class="tg drop">버림 · 짝 있음</span><div class="m">쿠팡</div><div class="a">27,600</div><div class="d">9/22 문자</div></div>

    <div class="pc bs rise" style="--d:5;left:340px"><div class="m">월세</div><div class="a">600,000</div><div class="d">9/23 · 계좌</div></div>
    <div class="lk" style="left:425px"></div>
    <div class="pc sm pair rise" style="--d:7;left:350px"><span class="tg drop">버림 · 짝 있음</span><div class="m">출금</div><div class="a">600,000</div><div class="d">9/23 문자</div></div>

    <div class="pc bs rise" style="--d:6;left:530px"><div class="m">에스케이텔레콤</div><div class="a">69,000</div><div class="d">9/24 · 카카오페이</div></div>
    <div class="pc sm charge rise" style="--d:8;left:540px"><span class="tg drop">버림 · 충전</span><div class="m">카카오페이 출금</div><div class="a">64,290</div><div class="d">9/24 문자 · 금액 다름</div></div>

    <div class="pc sm late rise" style="--d:9;left:920px"><span class="tg keep">유지 · 아직 동기화 전</span><div class="m">스타벅스</div><div class="a">5,600</div><div class="d">9/26 문자</div></div>
  </div>
  <div class="pr-note"><span class="pill fade" style="--d:10">예시 — 규칙과 64,290 / 69,000 사례는 실제</span></div>
  <aside class="notes">
    <p>merge.js가 하는 일을 장면으로 보겠습니다. 위는 뱅크샐러드, 아래는 결제 문자입니다. 파란 점선이 뱅크샐러드를 내보낸 시각이에요.</p>
    <p>(→) 내보내기 기간 안에서는 뱅크샐러드가 정답입니다. 금액이 같고 날짜가 하루 안쪽인 문자는 짝을 지어서 버립니다. 쿠팡 27,600원, 월세 60만원이 그렇게 빠집니다.</p>
    <p>(→) 까다로운 건 금액이 다른 경우입니다. 계좌에서 카카오페이로 <b>64,290원을 충전</b>했는데 뱅크샐러드에는 실제 결제인 <b>69,000원</b>으로 보입니다. 짝이 안 지어지죠. 그래서 내보내기 전의 충전 문자는 짝이 없어도 버립니다. 반대로 내보낸 뒤에 온 스타벅스 문자는 아직 뱅크샐러드에 안 올라온 것이니 유지합니다. 다음 내보내기 때 자연스럽게 정리돼요.</p>
  </aside>
</section>
"""

S_PROJLAB = """
<!-- 이달 예상 직접 움직여 보기 -->
<section class="slide" id="s-projlab" data-title="이달 예상, 직접 움직여 보기" data-act="3막 · 앱">
  <header class="hd"><div class="kicker rise">9월 실제 데이터 · 날짜를 끌어 보세요</div><h2 class="h2 rise" style="--d:1">23일, <span class="blue">월세 날</span>에 무슨 일이</h2></header>
  <div class="pl-chart fade" id="plChart" style="--d:2"></div>
  <input type="range" id="plDay" min="1" max="27" value="27" step="1" aria-label="9월 며칠까지의 데이터로 볼지" data-interactive>
  <div class="pl-r">
    <div class="pl-day rise" style="--d:3"><span>9월</span><b id="plDayN">27</b><span>일까지 본 예상</span></div>
    <div class="pl-v old rise" style="--d:4"><span class="lab">예전 · 하루 평균 × 30</span><div class="num"><span id="plOld">2,386,890</span><span class="u">원</span></div></div>
    <div class="pl-v new rise" style="--d:5"><span class="lab">지금 · 생활비만 늘리고 + 고정비 한 번</span><div class="num"><span id="plNew">2,428,703</span><span class="u">원</span></div></div>
    <div class="pl-cap rise" style="--d:6" id="plCap"></div>
  </div>
  <aside class="notes">
    <p>말로만 하면 감이 안 오니까 직접 움직여 보겠습니다. 9월 실제 데이터로, 아래 막대를 끌면 그 날짜까지의 데이터만 보고 계산한 이달 예상이 나옵니다.</p>
    <p>회색이 예전 방식, 파란색이 지금 방식입니다. 9월은 월세가 23일에 나갔어요. 예전 방식은 22일까지 고정비를 몰라서 예상을 <b>70만원 넘게 낮게</b> 봤고, 23일 하루에 <b>71만 8,680원</b>이 뜁니다. 월세가 3일에 나갔다면 반대로 630만원까지 튀었겠죠.</p>
    <p>파란 선은 1일부터 이번 달 고정비 전체를 알고 있어서 230만에서 270만원 사이에서 거의 평평합니다. 27일에는 두 값이 240만원 안팎으로 비슷해지고요. 예산 초과 판단도 이 파란 값 기준으로 바꿨습니다.</p>
  </aside>
</section>
"""

S_BACKLAB = f"""
<!-- 받은 돈 체크 → 합계 -->
<section class="slide" id="s-backlab" data-title="체크 한 번이 합계를 바꾼다" data-act="3막 · 앱">
  <header class="hd"><div class="kicker rise">눌러 보세요 · 9/27 실제 입금</div><h2 class="h2 rise" style="--d:1">체크 한 번이 <span class="blue">합계</span>를 바꾼다</h2></header>
  <div class="bl-list rise" style="--d:2" data-interactive>
    <button type="button" class="bl-row" data-amt="50000" data-interactive><span class="bl-ck">{CHECK}</span><span class="bl-m"><b>허*</b><span>9/21 · 국민은행</span></span><span class="bl-a">+50,000</span></button>
    <button type="button" class="bl-row" data-amt="75000" data-interactive><span class="bl-ck">{CHECK}</span><span class="bl-m"><b>이*규</b><span>9/17 · 카카오페이 머니</span></span><span class="bl-a">+75,000</span></button>
    <div class="bl-hid">› 숨긴 입금 11건 <i>충전 · 내 계좌끼리 · 자산 등록</i></div>
  </div>
  <div class="bl-r">
    <div class="bl-tot rise" style="--d:3"><div class="num"><span id="blTot">2,273,200</span><span class="u">원</span></div><div class="lab">이번 달 지출</div></div>
    <span class="bl-ret" id="blRet">돌려받은 돈 <span id="blRetN">−0</span>원</span>
    <div class="bl-w rise" style="--d:4"><div class="ic">위젯</div><div><div class="lab">위젯 숫자 · 월세·관리비 제외</div><div class="num"><span id="blWid">1,673,200</span><span class="u">원</span></div></div></div>
    <div class="bl-hint rise" style="--d:5">한 줄로 따로 빼서 카테고리 · 캘린더 · 위젯이 한 번에 맞는다</div>
  </div>
  <aside class="notes">
    <p>받은 돈이 실제로 어떻게 동작하는지 눌러 보겠습니다. 왼쪽은 9월 27일의 실제 입금 목록이고, 친구 이름은 가렸습니다.</p>
    <p>체크를 안 한 상태의 이번 달 지출은 <b>227만 3,200원</b>입니다. 친구가 돌려준 5만원과 7만 5천원을 체크하면 <b>214만 8,200원</b>이 되고, 위젯 숫자도 같이 내려갑니다.</p>
    <p>원래 결제의 카테고리에서 빼지 않고 <b>“돌려받은 돈” 음수 한 줄</b>로 넣기 때문에 합계, 카테고리, 캘린더, 위젯이 따로 계산할 필요 없이 한 번에 맞습니다. 맨 아래 숨긴 입금은 걸러낸 입금인데, 버리지 않고 접어 둔 거예요.</p>
  </aside>
</section>
"""

S_MOTIF = """
<!-- 숫자 하나가 거쳐 온 길 -->
<section class="slide" id="s-motif" data-title="숫자 하나가 거쳐 온 길" data-act="마무리" data-steps="3">
  <header class="hd"><div class="kicker rise">처음 장면의 그 숫자</div><h2 class="h2 rise" style="--d:1">숫자 하나가 <span class="blue">거쳐 온 길</span></h2></header>
  <div class="mt">
    <div class="mc rise" style="--d:2"><span class="d">8/26 · 1막</span><div class="num"><span data-count="1660993">1,660,993</span><span class="u">원</span></div><div class="w">첫 라이브</div><p>CODEF · 현대카드 한 장 · 원본 67건에서 취소·거절 2건을 뺀 8월 합계</p><span class="pill mono src">65건</span></div>
    <div class="mc" data-step="1"><span class="d">9/24 · 전환</span><div class="num"><span data-count="2168586">2,168,586</span><span class="u">원</span></div><div class="w">뱅크샐러드 첫 검증</div><p>9/1–24 엑셀 144행 → 레코드 100건, 예상치와 원 단위까지 일치</p><span class="pill mono src">100건</span></div>
    <div class="mc" data-step="2"><span class="d">9/24 밤 · 2막</span><div class="num"><span data-count="2198775">2,198,775</span><span class="u">원</span></div><div class="w">첫 실제 문자</div><p>USD 22.12 · RAILWAY → 당일 환율로 30,189원이 더해짐</p><span class="pill mono src">+30,189</span></div>
    <div class="mc now" data-step="3"><span class="d">9/27 · 지금</span><div class="num blue"><span data-count="2148200">2,148,200</span><span class="u">원</span></div><div class="w">돌려받은 돈까지</div><p>1년치 원장 1,862건 · 친구에게 돌려받은 125,000원을 뺀 이번 달 지출</p><span class="pill blue mono src">−125,000</span></div>
  </div>
  <div class="mt-foot rise" style="--d:3">같은 “이번 달 지출”이라는 숫자 하나 — 경로가 바뀔 때마다 무엇을 세는지가 조금씩 정확해졌다.</div>
  <aside class="notes">
    <p>처음 장면의 그 숫자로 돌아가 보겠습니다. 같은 “이번 달 지출”이라는 숫자 하나가 한 달 동안 이렇게 바뀌었습니다.</p>
    <p>8월 26일 첫 라이브는 <b>166만 993원</b>. CODEF로 현대카드 한 장만, 취소와 거절을 빼고 센 8월 합계였습니다.</p>
    <p>(→) 9월 24일, 뱅크샐러드로 바꾸고 처음 검증한 값이 <b>216만 8,586원</b>. 예상치와 원 단위까지 맞았습니다.</p>
    <p>(→) 그날 밤 첫 실제 문자, 달러로 찍힌 Railway 결제가 당일 환율로 더해져서 <b>219만 8,775원</b>.</p>
    <p>(→) 그리고 오늘, 친구에게 돌려받은 돈까지 빼서 <b>214만 8,200원</b>입니다. 경로가 바뀔 때마다 무엇을 세는지가 조금씩 정확해졌어요.</p>
  </aside>
</section>
"""

DV_CARD = {
    "s-act2": ("1막에서 얻은 것", "느린 일은 서버가 미리, 화면은 완성품만", "1,660,993", "8/26 첫 라이브 · CODEF · 카드 한 장"),
    "s-act3": ("2막에서 얻은 것", "정답은 하나(뱅크샐러드), 빈틈만 문자로", "2,168,586", "9/24 뱅크샐러드 첫 검증"),
    "s-act4": ("3막에서 얻은 것", "필터는 틀린다 — 걸러낸 것도 보여준다", "2,148,200", "9/27 돌려받은 돈 반영"),
}

# 표지의 'on'은 콜드 오픈으로 옮긴다(첫 장만 처음부터 보이게)
rep('<section class="slide on" id="s-cover"', '<section class="slide" id="s-cover"')
rep('<!-- 02 지금 -->', '')  # 주석 번호는 이제 안 맞아서 뺀다
cover_start = s.index('<section class="slide" id="s-cover"')
s = s[:cover_start] + S_OPEN.strip() + "\n\n" + s[cover_start:]


def insert_after_section(sec_id, html):
    global s
    a = s.index(f'id="{sec_id}"')
    b = s.index("</section>", a) + len("</section>")
    s = s[:b] + "\n" + html.rstrip() + s[b:]


def insert_before_section(sec_id, html):
    global s
    a = s.index(f'id="{sec_id}"')
    a = s.rfind("<section", 0, a)
    s = s[:a] + html.strip() + "\n\n" + s[a:]


insert_after_section("s-acts", S_WALLS)
insert_after_section("s-layers", S_JOURNEY)
insert_after_section("s-merge", S_PAIR)
insert_after_section("s-back", S_BACKLAB)
insert_after_section("s-proj", S_PROJLAB)
insert_before_section("s-end", S_MOTIF)

for sid, (k, q, n, c) in DV_CARD.items():
    a = s.index(f'id="{sid}"')
    b = s.index("<aside", a)
    card = (f'<div class="dv-card rise" style="--d:4"><span class="k">{k}</span><div class="q">{q}</div>'
            f'<div class="hr"></div><span class="k">그때 위젯이 보여준 숫자</span>'
            f'<div class="n"><span data-count="{n.replace(",", "")}" data-delay="700">{n}</span><small>원</small></div><div class="c">{c}</div></div>\n  ')
    s = s[:b] + card + s[b:]

# 막 구분 장 대사에 '얻은 것' 한 줄
rep('<aside class="notes"><p>2막, 뱅크샐러드와 결제 문자로 바꾼 뒤의 구조입니다.</p></aside>',
    '<aside class="notes"><p>1막에서 얻은 건 한 줄입니다. <b>느린 일은 서버가 미리, 화면은 완성품만.</b> 그때 위젯이 보여준 숫자는 166만 993원이었습니다.</p><p>2막, 뱅크샐러드와 결제 문자로 바꾼 뒤의 구조입니다.</p></aside>')

rep('<p>3막, 앱 기능입니다. 9월 13일부터 27일까지 만든 화면들이에요.</p>',
    '<p>2막에서 얻은 건 <b>정답은 하나, 빈틈만 문자로</b>입니다. 뱅크샐러드가 정답이고, 문자는 아직 안 올라온 결제만 메웁니다. 이때 위젯 숫자는 216만 8,586원.</p><p>3막, 앱 기능입니다. 9월 13일부터 27일까지 만든 화면들이에요.</p>')
rep('<p>마지막 4막, 일하는 방식과 배운 것입니다.</p>',
    '<p>3막에서 얻은 건 <b>필터는 틀린다, 걸러낸 것도 보여준다</b>입니다. 지금 위젯 숫자는 214만 8,200원이에요.</p><p>마지막 4막, 일하는 방식과 배운 것입니다.</p>')

# 표지 대사: 인사는 콜드 오픈으로 옮겼다
rep('<p>안녕하세요, 김일섭입니다. 오늘은 지난 한 달 동안 만든 <b>개인 지출 위젯</b> 이야기를 해 보려고 합니다.</p>',
    '<p>방금 본 장면이 오늘의 주제, 지난 한 달 동안 만든 <b>개인 지출 위젯</b>입니다.</p>')

# ─────────────────────────────── 하단 막대 · 겹침 화면 ───────────────────────────────
rep('<i class="prog" id="prog"></i>', '<i class="prog" id="prog"></i>\n  <div class="acts" id="acts" aria-label="막 이동"></div>')
rep('<span class="sep hide-s"></span>',
    '<button type="button" id="laserBtn" class="hide-s" aria-pressed="false">레이저 <kbd>L</kbd></button>\n'
    '  <button type="button" id="helpBtn" class="hide-s" aria-label="단축키 보기">?</button>\n'
    '  <span class="sep hide-s"></span>')
rep('<div class="toc" id="toc" hidden>',
    '<div class="help" id="help" hidden><div class="help-c" role="dialog" aria-label="단축키"><h3>단축키</h3><dl>'
    '<dt><kbd>→</kbd><kbd>Space</kbd></dt><dd>다음 (단계가 있으면 이 장의 다음 내용)</dd>'
    '<dt><kbd>←</kbd></dt><dd>이전</dd>'
    '<dt><kbd>N</kbd></dt><dd>대사 · 타이머</dd>'
    '<dt><kbd>O</kbd></dt><dd>목차</dd>'
    '<dt><kbd>L</kbd></dt><dd>레이저 포인터</dd>'
    '<dt><kbd>B</kbd></dt><dd>화면 잠시 가리기</dd>'
    '<dt><kbd>R</kbd></dt><dd>이 장 다시 재생</dd>'
    '<dt><kbd>F</kbd></dt><dd>전체 화면</dd>'
    '<dt><kbd>12</kbd><kbd>Enter</kbd></dt><dd>12번 장으로</dd>'
    '</dl><p>한글 입력 중이면 ㅜ·ㅐ·ㅣ·ㅠ·ㄱ·ㄹ도 같은 키로 동작합니다. 하단 파란 선의 구간을 누르면 그 막의 첫 장으로 갑니다.</p></div></div>\n'
    '<div class="toc" id="toc" hidden>')

# ─────────────────────────────── 스크립트 ───────────────────────────────
JS_DATA = r"""
  // 9월 고정비가 나간 날(9/27 요약) · 아직 안 나간 것은 예상액
  var FIXPAID = [[10, 5500], [14, 69000], [15, 23100], [17, 1900], [23, 600000], [24, 30180]], FIXPEND = 115000 + 7890;
"""
rep("  function cum(a){", JS_DATA + "  function cum(a){")

JS_MORE = r"""

  // ══ 3판: 새 장의 동작 ══
  function later(s, ms, fn){ (s._ts || (s._ts = [])).push(setTimeout(fn, reduce ? 0 : ms)); }
  function clearLater(s){ (s._ts || []).forEach(clearTimeout); s._ts = []; if (s._raf) cancelAnimationFrame(s._raf); }
  function tween(el, from, to, dur){
    cancelAnimationFrame(el._tw);
    if (reduce) { el.textContent = fmt(to); return; }
    var t0 = performance.now();
    (function f(now){ var p = Math.min(1, (now - t0) / dur), e = 1 - Math.pow(1 - p, 3); el.textContent = fmt(from + (to - from) * e); if (p < 1) el._tw = requestAnimationFrame(f); })(t0);
  }
  function replay(){ var i = cur, s = slides[i]; if (!s) return; if (hooks[s.id]) hooks[s.id].leave(s); cur = -1; deck.dataset.dir = ''; go(i, 0); }

  var more = {
    's-open': {
      enter: function(s){
        var steps = $$('.op-step', s), pipe = $$('.op-pipe span', s), num = $('#opNum', s), w = $('#opWidget', s);
        var noti = $('#opNoti', s), delta = $('#opDelta', s), rb = $('#opReplay', s);
        steps.forEach(function(e){ e.classList.remove('lit'); }); pipe.forEach(function(e){ e.classList.remove('lit', 'done'); });
        noti.classList.remove('in'); delta.classList.remove('in'); w.classList.remove('bump'); rb.classList.remove('show');
        num.textContent = fmt(1533500);
        function lit(k){ pipe.forEach(function(e){ var p = +e.dataset.p; e.classList.toggle('lit', p === k); if (p < k) e.classList.add('done'); }); }
        later(s, 1100, function(){ steps[0].classList.add('lit'); });
        later(s, 2100, function(){ steps[1].classList.add('lit'); noti.classList.add('in'); lit(1); });
        later(s, 2700, function(){ lit(2); });
        later(s, 3200, function(){ lit(3); steps[2].classList.add('lit'); });
        later(s, 3700, function(){ lit(4); });
        later(s, 4150, function(){ lit(5); });
        later(s, 4600, function(){ lit(6); });
        later(s, 5100, function(){ lit(7); steps[3].classList.add('lit'); noti.classList.remove('in'); w.classList.add('bump'); delta.classList.add('in'); tween(num, 1533500, 1548200, 900); });
        later(s, 5700, function(){ w.classList.remove('bump'); });
        later(s, 6400, function(){ pipe.forEach(function(e){ e.classList.remove('lit'); e.classList.add('done'); }); rb.classList.add('show'); });
      },
      leave: function(s){ clearLater(s); }
    },
    's-journey': {
      enter: function(s){ $$('svg', s).forEach(function(v){ try { v.setCurrentTime(0); } catch (e) {} }); },
      leave: function(){}
    },
    's-projlab': {
      enter: function(s){
        var inp = $('#plDay', s), cs = cum(D.sep), n = cs.length;
        function fixedTo(d){ var paid = 0, all = FIXPEND; FIXPAID.forEach(function(f){ all += f[1]; if (f[0] <= d) paid += f[1]; }); return [paid, all]; }
        function oldP(d){ return Math.round(cs[d - 1] / d) * 30; }
        function newP(d){ var f = fixedTo(d); return Math.round((cs[d - 1] - f[0]) / d * 30) + f[1]; }
        var olds = [], news = [];
        for (var d = 1; d <= n; d++) { olds.push(oldP(d)); news.push(newP(d)); }
        var host = $('#plChart', s), W = 760, H = 380, L = 64, R = 740, T = 14, B = 340;
        var MAXV = 3000000;
        var X = function(d){ return L + (d - 1) * (R - L) / 29; }, Y = function(v){ return B - Math.min(v, MAXV) / MAXV * (B - T); };
        var path = function(a){ return 'M' + a.map(function(v, i){ return X(i + 1).toFixed(1) + ',' + Y(v).toFixed(1); }).join(' L'); };
        var g = '';
        [1, 2, 3].forEach(function(m){ var y = Y(m * 1e6); g += '<line x1="' + L + '" x2="' + R + '" y1="' + y + '" y2="' + y + '" stroke="#EEF1F6"/><text class="ax-t" x="' + (L - 12) + '" y="' + (y + 4) + '" text-anchor="end">' + m + '00만</text>'; });
        g += '<line x1="' + L + '" x2="' + R + '" y1="' + B + '" y2="' + B + '" stroke="#D3DBE8"/>';
        [1, 10, 23, 30].forEach(function(d){ g += '<text class="ax-t" x="' + X(d) + '" y="' + (B + 24) + '" text-anchor="middle">' + d + '일</text>'; });
        host.innerHTML = '<svg viewBox="0 0 ' + W + ' ' + H + '" role="img" aria-label="9월 이달 예상 두 방식 비교">' + g +
          '<line x1="' + L + '" x2="' + R + '" y1="' + Y(D.budget) + '" y2="' + Y(D.budget) + '" stroke="#0B4FD1" stroke-dasharray="5 6" stroke-width="1.5"/>' +
          '<text class="ax-t" x="' + R + '" y="' + (Y(D.budget) - 8) + '" text-anchor="end" style="fill:#0B4FD1">예산 230만</text>' +
          '<rect x="' + (X(23) - 10) + '" y="' + T + '" width="20" height="' + (B - T) + '" fill="#EBF2FF"/>' +
          '<text class="ax-t" x="' + X(23) + '" y="' + (T + 14) + '" text-anchor="middle" style="fill:#0B4FD1;font-weight:600">월세</text>' +
          '<path class="draw" style="--d:2" pathLength="1" d="' + path(olds) + '" stroke="#BCC5D6" stroke-width="3" fill="none" stroke-linejoin="round"/>' +
          '<path class="draw" style="--d:5" pathLength="1" d="' + path(news) + '" stroke="#0B4FD1" stroke-width="4" fill="none" stroke-linejoin="round" stroke-linecap="round"/>' +
          '<line id="plCur" y1="' + T + '" y2="' + B + '" stroke="#0A1633" stroke-width="1" stroke-dasharray="3 3"/>' +
          '<circle id="plDotO" r="6" fill="#fff" stroke="#8590AA" stroke-width="3"/><circle id="plDotN" r="7" fill="#0B4FD1" stroke="#fff" stroke-width="3"/></svg>';
        var cur_ = $('#plCur', s), dO = $('#plDotO', s), dN = $('#plDotN', s);
        var oEl = $('#plOld', s), nEl = $('#plNew', s), dEl = $('#plDayN', s), cap = $('#plCap', s);
        function show(d){
          d = Math.max(1, Math.min(n, d | 0));
          inp.value = d; inp.style.setProperty('--p', ((d - 1) / (n - 1) * 100) + '%');
          dEl.textContent = d; oEl.textContent = fmt(olds[d - 1]); nEl.textContent = fmt(news[d - 1]);
          cur_.setAttribute('x1', X(d)); cur_.setAttribute('x2', X(d));
          dO.setAttribute('cx', X(d)); dO.setAttribute('cy', Y(olds[d - 1])); dN.setAttribute('cx', X(d)); dN.setAttribute('cy', Y(news[d - 1]));
          var gap = olds[d - 1] - news[d - 1];
          cap.innerHTML = d === 23 ? '월세 60만원이 나간 날 — 예전 방식이 하루 만에 <b>+' + fmt(olds[22] - olds[21]) + '원</b> 뛴다'
            : d < 23 ? '월세 전 — 예전 방식은 고정비를 몰라 <b>' + fmt(Math.abs(gap)) + '원 ' + (gap < 0 ? '낮게' : '높게') + '</b> 본다'
            : '월세 뒤 — 두 방식의 차이 <b>' + fmt(Math.abs(gap)) + '원</b>';
        }
        inp.oninput = function(){ s._touched = true; show(+inp.value); };
        inp.onpointerup = function(){ inp.blur(); };
        s._touched = false; show(1);
        // 들어오면 1일 → 27일로 한 번 훑는다(만지면 멈춘다)
        var t0 = null;
        later(s, 1400, function(){
          (function f(now){ if (s._touched) return; if (t0 === null) t0 = now; var p = Math.min(1, (now - t0) / 4200); show(1 + Math.round(p * (n - 1))); if (p < 1) s._raf = requestAnimationFrame(f); })(performance.now());
        });
      },
      leave: function(s){ clearLater(s); }
    },
    's-backlab': {
      enter: function(s){
        var rows = $$('.bl-row', s), tot = $('#blTot', s), wid = $('#blWid', s), ret = $('#blRet', s), retN = $('#blRetN', s);
        var BASE = 2273200, WBASE = 1673200, prev = 0;
        function sum(){ return rows.reduce(function(t, r){ return t + (r.classList.contains('on') ? +r.dataset.amt : 0); }, 0); }
        function upd(){
          var r = sum();
          tween(tot, BASE - prev, BASE - r, 700); tween(wid, WBASE - prev, WBASE - r, 700); prev = r;
          retN.textContent = '−' + fmt(r); ret.classList.toggle('in', r > 0);
          rows.forEach(function(x){ x.setAttribute('aria-pressed', x.classList.contains('on') ? 'true' : 'false'); });
        }
        rows.forEach(function(r){ r.classList.remove('on'); r.onclick = function(e){ e.stopPropagation(); s._touched = true; r.classList.toggle('on'); upd(); r.blur(); }; });
        prev = 0; tot.textContent = fmt(BASE); wid.textContent = fmt(WBASE); ret.classList.remove('in');
        s._touched = false;
        later(s, 1800, function(){ if (!s._touched) { rows[0].classList.add('on'); upd(); } });
        later(s, 3000, function(){ if (!s._touched) { rows[1].classList.add('on'); upd(); } });
      },
      leave: function(s){ clearLater(s); }
    }
  };
  Object.keys(more).forEach(function(k){ hooks[k] = more[k]; });

  // ── 막 진행 막대: 막마다 한 구간, 누르면 그 막의 첫 장 ──
  var actsEl = $('#acts'), actGroups = [];
  function actKey(s){ var a = (s.dataset.act || '표지').split(' · ')[0]; return a; }
  slides.forEach(function(s, i){
    var k = actKey(s), g = actGroups[actGroups.length - 1];
    if (!g || g.k !== k) { g = { k: k, from: i, to: i }; actGroups.push(g); } else g.to = i;
  });
  actGroups.forEach(function(g){
    var b = document.createElement('button'); b.type = 'button'; b.style.setProperty('--n', g.to - g.from + 1);
    b.setAttribute('aria-label', g.k + ' · ' + (g.from + 1) + '–' + (g.to + 1) + '장');
    b.innerHTML = '<i></i><span></span>'; b.querySelector('span').textContent = g.k + ' · ' + (g.from + 1) + '–' + (g.to + 1);
    b.addEventListener('click', function(e){ e.stopPropagation(); go(g.from, 0); b.blur(); });
    g.el = b; actsEl.appendChild(b);
  });
  function updateActs(){
    actGroups.forEach(function(g){
      var f = cur > g.to ? 1 : cur < g.from ? 0 : (cur - g.from + 1) / (g.to - g.from + 1);
      g.el.style.setProperty('--f', f);
    });
  }

  // ── 레이저 · 가리기 · 도움말 ──
  var laser = document.createElement('div'); laser.className = 'laser'; document.body.appendChild(laser);
  var trail = [0, 1, 2, 3, 4].map(function(){ var t = document.createElement('div'); t.className = 'laser t'; document.body.appendChild(t); return { el: t, x: 0, y: 0 }; });
  var lx = -100, ly = -100, laserOn = false, laserBtn = $('#laserBtn');
  document.addEventListener('pointermove', function(e){ lx = e.clientX; ly = e.clientY; if (laserOn) laser.style.transform = 'translate(' + lx + 'px,' + ly + 'px)'; }, { passive: true });
  (function trailTick(){
    if (laserOn) { var px = lx, py = ly; trail.forEach(function(t){ t.x += (px - t.x) * .35; t.y += (py - t.y) * .35; t.el.style.transform = 'translate(' + t.x + 'px,' + t.y + 'px)'; px = t.x; py = t.y; }); }
    requestAnimationFrame(trailTick);
  })();
  function setLaser(on){ laserOn = on; app.classList.toggle('lasering', on); laserBtn.setAttribute('aria-pressed', on ? 'true' : 'false'); laser.style.transform = 'translate(' + lx + 'px,' + ly + 'px)'; }
  laserBtn.addEventListener('click', function(){ setLaser(!laserOn); });
  var blank = document.createElement('div'); blank.className = 'blank'; blank.innerHTML = '<i></i>'; vp.appendChild(blank);
  blank.addEventListener('click', function(e){ e.stopPropagation(); blank.classList.remove('on'); });
  var help = $('#help');
  function toggleHelp(on){ help.hidden = on === undefined ? !help.hidden : !on; }
  $('#helpBtn').addEventListener('click', function(){ toggleHelp(); $('#helpBtn').blur(); });
  laserBtn.addEventListener('click', function(){ laserBtn.blur(); });
  help.addEventListener('click', function(e){ if (e.target === help) toggleHelp(false); });
  var opReplay = $('#opReplay'); if (opReplay) opReplay.addEventListener('click', function(e){ e.stopPropagation(); opReplay.blur(); replay(); });
"""
rep("  function svgs(s, run){", JS_MORE + "\n  function svgs(s, run){")

# go(): 방향 표시와 떠나는 장의 밀려나는 움직임
rep("      cur = i;\n      s.classList.remove('on'); void s.offsetWidth; s.classList.add('on');",
    "      var dir = cur < 0 ? '' : (i > cur ? 'f' : 'b');\n"
    "      deck.dataset.dir = dir;\n"
    "      if (cur >= 0 && dir) { var oo = slides[cur]; oo.classList.remove('was-f', 'was-b'); void oo.offsetWidth; oo.classList.add('was-' + dir); clearTimeout(oo._wt); oo._wt = setTimeout(function(){ oo.classList.remove('was-f', 'was-b'); }, 620); }\n"
    "      cur = i;\n      s.classList.remove('on'); void s.offsetWidth; s.classList.add('on');")

rep("    prog.style.width = ((cur + 1) / N * 100) + '%';", "    prog.style.width = ((cur + 1) / N * 100) + '%';\n    updateActs();")

rep("    else if (k === 'f' || k === 'F' || k === 'ㄹ') toggleFs();",
    "    else if (k === 'f' || k === 'F' || k === 'ㄹ') toggleFs();\n"
    "    else if (k === 'l' || k === 'L' || k === 'ㅣ') setLaser(!laserOn);\n"
    "    else if (k === 'b' || k === 'B' || k === 'ㅠ') blank.classList.toggle('on');\n"
    "    else if (k === 'r' || k === 'R' || k === 'ㄱ') replay();\n"
    "    else if (k === '?' || k === 'h' || k === 'H' || k === 'ㅗ') toggleHelp();")

# 도움말이 열려 있으면 Esc로 닫기
rep("    if (!toc.hidden) {", "    if (!help.hidden) { if (k === 'Escape' || k === '?' || k === 'h' || k === 'H' || k === 'ㅗ') { toggleHelp(false); e.preventDefault(); } return; }\n    if (!toc.hidden) {")

(HERE / "deck-v3.html").write_text(s, encoding="utf-8")  # build_v4.py가 이걸 읽어 deck.html을 만든다
print("slides:", s.count('class="slide'), "bytes:", len(s.encode("utf-8")))
