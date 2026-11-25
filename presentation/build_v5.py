# -*- coding: utf-8 -*-
"""발표자료 5판: deck-v4.html → deck.html

사용자 요청(2026-09-27): "더 업그레이드해줘" (+ 테마 '가출한' → '박살난'은 build_v4.py에서)
- 발표자 화면(P): 새 창에 현재 화면 + 다음 화면 미리보기 + 큰 대사 + 경과 시간·시계, 두 창은 BroadcastChannel로 같이 넘어간다
- 메일 한 통의 여정: 메일 → Gmail API → 암호 zip → 다시 포장 → 엑셀 → 지출만 → 원장 → 요약, 모양이 바뀌며 지나간다
- AI가 금액을 지어내면?: AI 답을 골라 보면 applyAiResult와 같은 규칙으로 통과/거부(남은 약점까지)
- 부록: 자주 받을 질문 목록 + 5장(비용·보안·왜 서버·문자 누락·Claude Code와 일한 방식)

다시 만들려면: python3 build_v3.py && python3 build_v4.py && python3 build_v5.py && python3 build_v6.py
"""
from pathlib import Path

HERE = Path(__file__).resolve().parent
s = (HERE / "deck-v4.html").read_text(encoding="utf-8")


def sub(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:90])
    s = s.replace(a, b)


I = {  # 선 아이콘(24px)
    "mail": '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3.5 7l8.5 6 8.5-6"/>',
    "find": '<circle cx="11" cy="11" r="6"/><path d="M20 20l-4.5-4.5"/>',
    "lock": '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
    "box": '<path d="M3 7l9-4 9 4v10l-9 4-9-4z"/><path d="M3 7l9 4 9-4M12 11v10"/>',
    "grid": '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 9h18M3 14h18M9 4v16"/>',
    "rows": '<path d="M4 6h16M4 12h10M4 18h13"/>',
    "layers": '<path d="M12 3l9 5-9 5-9-5 9-5z"/><path d="M3 13l9 5 9-5"/>',
    "phone": '<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M11 18.5h2"/>',
}


def ico(k, cls="ico"):
    return f'<svg class="{cls}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">{I[k]}</svg>'


CSS = r"""
/* ══ 5판 ══ */
/* 메일 한 통의 여정 */
#s-mailflow .mf{position:absolute;left:72px;right:72px;top:224px;height:200px}
#s-mailflow .mf-line{position:absolute;left:60px;right:60px;top:118px;height:2px;background:var(--line-2)}
#s-mailflow .mf-fill{position:absolute;left:60px;top:118px;height:2px;width:0;background:var(--blue);transition:width .9s var(--ease)}
#s-mailflow .mf-st{position:absolute;top:109px;width:146px;margin-left:-73px;display:flex;flex-direction:column;align-items:center;text-align:center}
#s-mailflow .mf-st i{width:20px;height:20px;border-radius:50%;background:#fff;border:2px solid var(--line-2);transition:background .4s,border-color .4s,transform .4s var(--ease)}
#s-mailflow .mf-st b{margin-top:14px;font:600 16px/1.25 var(--sans);color:var(--ink-3);transition:color .4s}
#s-mailflow .mf-st small{margin-top:6px;font:500 12px/1.35 var(--mono);color:var(--ink-4);transition:color .4s}
#s-mailflow .mf-st.done i{background:var(--blue);border-color:var(--blue)}
#s-mailflow .mf-st.now i{background:var(--blue);border-color:var(--blue);transform:scale(1.35);box-shadow:0 0 0 7px var(--blue-soft)}
#s-mailflow .mf-st.done b,#s-mailflow .mf-st.now b{color:var(--ink)}
#s-mailflow .mf-st.now small{color:var(--blue)}
#s-mailflow .mf-obj{position:absolute;top:0;width:136px;height:78px;margin-left:-68px;border-radius:16px;background:var(--blue);color:#fff;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;box-shadow:0 20px 36px -18px rgba(11,79,209,.7);transition:left .85s var(--ease)}
#s-mailflow .mf-obj::after{content:"";position:absolute;left:50%;bottom:-8px;margin-left:-8px;border:8px solid transparent;border-bottom:0;border-top-color:var(--blue)}
#s-mailflow .mf-obj .ico{width:26px;height:26px}
#s-mailflow .mf-obj span{font:600 14px/1 var(--sans)}
#s-mailflow .mf-obj.morph .ico,#s-mailflow .mf-obj.morph span{animation:mfMorph .5s var(--ease)}
@keyframes mfMorph{from{opacity:0;transform:scale(.6) rotate(-8deg)}}
#s-mailflow .mf-det{position:absolute;left:72px;top:470px;width:760px;min-height:170px;padding:24px 28px;border-radius:20px;background:var(--paper);border:1px solid var(--line)}
#s-mailflow .mf-det .lab{font:600 12px/1 var(--mono);letter-spacing:.12em;color:var(--blue)}
#s-mailflow .mf-det .tx{margin-top:14px;font:500 19px/1.6 var(--sans);color:var(--ink)}
#s-mailflow .mf-det .tx.in{animation:rise .6s var(--ease) both}
#s-mailflow .mf-det code{font:500 16px/1 var(--mono);padding:3px 8px;border-radius:6px;background:#fff;border:1px solid var(--line-2);color:var(--ink)}
#s-mailflow .mf-det em{font-style:normal;color:var(--blue);font-weight:600}
#s-mailflow .mf-det s{color:var(--ink-4)}
#s-mailflow .mf-tl{display:flex;height:34px;margin-top:14px;border-radius:9px;overflow:hidden;font:600 13px/34px var(--sans);text-align:center}
#s-mailflow .mf-tl span{background:#E9EDF4;color:var(--ink-3)}
#s-mailflow .mf-tl span.new{background:var(--blue);color:#fff;animation:mfSwap 1s var(--ease) both}
@keyframes mfSwap{from{filter:saturate(0);opacity:.4}}
#s-mailflow .mf-r{position:absolute;left:870px;right:72px;top:470px;height:170px;display:flex;flex-direction:column;justify-content:space-between;align-items:flex-end;text-align:right}
#s-mailflow .mf-r .slow{font:500 13px/1.5 var(--mono);color:var(--ink-3)}
#s-mailflow .mf-r .num{font-size:104px;color:var(--blue);opacity:.14;transition:opacity .6s,transform .6s var(--ease);transform:scale(.92);transform-origin:100% 100%}
#s-mailflow.fin .mf-r .num{opacity:1;transform:none}
#s-mailflow .mf-r .lab{font:500 15px/1.4 var(--sans);color:var(--ink-2)}

/* AI가 금액을 지어내면? */
#s-aicheck .ac-sms{position:absolute;left:72px;top:226px;width:350px}
#s-aicheck .ac-sms .meta{font:500 12.5px/1 var(--mono);color:var(--ink-3);margin-bottom:10px}
#s-aicheck .ac-sms pre{margin:0;padding:20px 22px;border-radius:22px 22px 22px 6px;background:#EEF1F6;font:500 18px/1.75 var(--mono);color:var(--ink);white-space:pre-wrap}
#s-aicheck .ac-sms mark{border-radius:5px;padding:1px 2px;background:var(--blue-soft);color:var(--blue);animation:acMark .5s var(--ease)}
#s-aicheck .ac-sms mark.bad{background:#FFF1DB;color:#9A5B00}
@keyframes acMark{from{background:transparent}}
#s-aicheck .ac-sms .cap{margin-top:12px;font:500 13px/1.5 var(--sans);color:var(--ink-3)}
#s-aicheck .ac-mid{position:absolute;left:456px;top:226px;width:340px}
#s-aicheck .ac-mid .lab,#s-aicheck .ac-right .lab{font:600 12px/1 var(--mono);letter-spacing:.12em;color:var(--blue);margin-bottom:12px;display:block}
#s-aicheck .ac-opts{display:flex;flex-direction:column;gap:8px}
#s-aicheck .ac-opts button{display:flex;justify-content:space-between;align-items:center;height:44px;padding:0 16px;border-radius:12px;border:1px solid var(--line-2);background:#fff;font:500 15.5px/1 var(--sans);color:var(--ink-2);cursor:pointer;text-align:left;transition:border-color .2s,background .2s,color .2s}
#s-aicheck .ac-opts button small{font:500 12px/1 var(--mono);color:var(--ink-4)}
#s-aicheck .ac-opts button:hover{border-color:var(--blue-3)}
#s-aicheck .ac-opts button[aria-pressed="true"]{border-color:var(--blue);background:var(--blue-soft);color:var(--blue)}
#s-aicheck .ac-json{margin-top:14px;padding:14px 18px;border-radius:14px;background:var(--navy);font:500 14.5px/1.7 var(--mono);color:#C9D6F2;white-space:pre}
#s-aicheck .ac-json .v{color:#fff;font-weight:600}
#s-aicheck .ac-right{position:absolute;left:830px;right:72px;top:226px}
#s-aicheck .ac-ck{display:flex;flex-direction:column;gap:8px}
#s-aicheck .ac-ck div{display:grid;grid-template-columns:30px 1fr;align-items:center;min-height:44px;padding:8px 14px;border-radius:12px;border:1px solid var(--line);font:500 15.5px/1.35 var(--sans);color:var(--ink-3);transition:all .3s}
#s-aicheck .ac-ck div i{width:20px;height:20px;border-radius:50%;border:2px solid var(--line-2);display:grid;place-items:center;font:700 12px/1 var(--sans);font-style:normal;color:#fff;transition:all .3s}
#s-aicheck .ac-ck div.ok{color:var(--ink);border-color:#CFE0FF}
#s-aicheck .ac-ck div.ok i{background:var(--blue);border-color:var(--blue)}
#s-aicheck .ac-ck div.no{color:#B42318;border-color:#F6C9C4;background:#FFF6F5}
#s-aicheck .ac-ck div.no i{background:#D92D20;border-color:#D92D20}
#s-aicheck .ac-ck div.fix{color:#9A5B00;border-color:#F5DDB0;background:#FFFAF0}
#s-aicheck .ac-ck div.fix i{background:#DC8A00;border-color:#DC8A00}
#s-aicheck .ac-opts button{height:58px;font-size:18px}
#s-aicheck .ac-opts button small{font-size:14px}
#s-aicheck .ac-read{margin-top:16px;padding:16px 20px;border-radius:16px;background:var(--navy);color:#fff;display:flex;flex-direction:column;gap:8px}
#s-aicheck .ac-read span{font:500 13px/1 var(--mono);color:#C9D6F2}
#s-aicheck .ac-read b{font:800 32px/1 var(--display);letter-spacing:-.02em}
#s-aicheck .ac-q{padding:20px 22px;border-radius:16px;border:2px solid var(--line-2);font:600 24px/1.3 var(--sans);color:var(--ink-2);transition:all .3s}
#s-aicheck .ac-q.ok{border-color:var(--blue);background:var(--blue-soft);color:var(--ink)}
#s-aicheck .ac-q.no{border-color:#F6C9C4;background:#FFF6F5;color:#B42318}
#s-aicheck .ac-v b{font-size:24px}
#s-aicheck .ac-rule{position:absolute;left:72px;right:72px;top:604px;display:flex;align-items:center;gap:16px;padding:14px 22px;border-radius:16px;background:var(--blue-soft);font:600 19px/1.4 var(--sans);color:var(--ink)}
#s-aicheck .ac-rule b{flex:none;font:600 13px/1 var(--mono);letter-spacing:.1em;color:var(--blue)}
#s-aicheck .ac-v{margin-top:14px;padding:16px 18px;border-radius:16px;min-height:86px;display:flex;flex-direction:column;gap:6px;opacity:0;transform:translateY(8px);transition:opacity .4s,transform .5s var(--ease)}
#s-aicheck .ac-v.in{opacity:1;transform:none}
#s-aicheck .ac-v b{font:700 21px/1.2 var(--sans)}
#s-aicheck .ac-v span{font:500 14px/1.45 var(--sans)}
#s-aicheck .ac-v.pass{background:var(--blue);color:#fff}
#s-aicheck .ac-v.drop{background:#FDECEA;color:#B42318}
#s-aicheck .ac-v.warn{background:#FFF1DB;color:#7A4700}

/* 부록 */
#s-qa .qa-list{position:absolute;left:72px;right:72px;top:222px;display:flex;flex-direction:column;gap:10px}
#s-qa .qa-list button{display:grid;grid-template-columns:64px 1fr auto 30px;align-items:center;height:76px;padding:0 22px;border-radius:16px;border:1px solid var(--line-2);background:#fff;text-align:left;cursor:pointer;transition:border-color .2s,transform .25s var(--ease),box-shadow .25s}
#s-qa .qa-list button:hover{border-color:var(--blue);transform:translateX(6px);box-shadow:0 16px 30px -24px rgba(11,79,209,.6)}
#s-qa .qa-list .n{font:600 14px/1 var(--mono);color:var(--blue)}
#s-qa .qa-list b{font:700 22px/1.2 var(--sans);letter-spacing:-.02em;color:var(--ink)}
#s-qa .qa-list small{font:500 15px/1 var(--sans);color:var(--ink-3);padding-right:18px}
#s-qa .qa-list svg{width:20px;height:20px;color:var(--blue)}
.qa .qa-ans{position:absolute;left:72px;top:232px;width:430px;display:flex;flex-direction:column;gap:14px}
.qa .qa-ans .lab{font:600 12px/1 var(--mono);letter-spacing:.12em;color:var(--ink-3)}
.qa .qa-ans .big{font:700 38px/1.22 var(--sans);letter-spacing:-.035em;color:var(--ink)}
.qa .qa-ans .big b{color:var(--blue);font-weight:700}
.qa .qa-ans p{margin:0;font:400 18px/1.6 var(--sans);color:var(--ink-2)}
.qa .qa-rows{position:absolute;left:560px;right:72px;top:222px;display:flex;flex-direction:column;gap:10px}
.qa .qr{display:grid;grid-template-columns:112px 1fr;align-items:baseline;gap:12px;padding:16px 20px;border-radius:16px;border:1px solid var(--line-2);background:#fff}
.qa .qr .k{font:600 13px/1.4 var(--mono);color:var(--blue)}
.qa .qr .t{font:500 17px/1.5 var(--sans);color:var(--ink)}
.qa .qr .t small{display:block;margin-top:2px;font:400 14.5px/1.45 var(--sans);color:var(--ink-3)}
.qa .qa-weak{position:absolute;left:560px;right:72px;top:612px;display:flex;align-items:center;gap:12px;padding:14px 20px;border-radius:14px;background:#FFF7EA;border:1px dashed #EBC98B;font:500 15.5px/1.45 var(--sans);color:#7A4700}
.qa .qa-weak b{flex:none;font:600 12px/1 var(--mono);letter-spacing:.1em;color:#B26A00}
.qa .qa-back{position:absolute;left:72px;top:640px;display:inline-flex;align-items:center;gap:8px;height:36px;padding:0 14px;border-radius:10px;border:1px solid var(--line-2);background:#fff;font:500 14px/1 var(--sans);color:var(--ink-2);cursor:pointer}
.qa .qa-back:hover{border-color:var(--blue);color:var(--blue)}
.qa .qa-back svg{width:16px;height:16px}
#s-q1 .cost{display:flex;flex-direction:column;gap:14px;margin-top:10px}
#s-q1 .cost div{display:flex;flex-direction:column;gap:7px}
#s-q1 .cost span{font:500 13.5px/1 var(--sans);color:var(--ink-3)}
#s-q1 .cost i{display:block;height:34px;border-radius:9px;width:var(--w);min-width:10px;background:var(--blue);transform-origin:0 50%}
#s-q1 .cost .b i{background:#D3DBE8}
#s-q1.on .cost i{animation:growX 1.2s var(--ease) both;animation-delay:var(--dl)}
@keyframes growX{from{transform:scaleX(0)}}
#s-q1 .cost em{font:700 22px/1 var(--display);font-style:normal;color:var(--ink);font-variant-numeric:tabular-nums}
#s-q1 .cost .a em{color:var(--blue)}

/* 발표자 화면 */
.pv{display:none}
.app.presenter{display:grid;grid-template-columns:minmax(0,1fr) 420px;grid-template-rows:minmax(0,1fr) minmax(200px,38vh) 52px}
.presenter .viewport{grid-column:1;grid-row:1}
.presenter .notes-panel{display:block !important;grid-column:1;grid-row:2;height:auto;overflow:hidden}
.presenter .np-side,.presenter .np-next{display:none}
.presenter .np-body{height:100%;font-size:23px;line-height:1.75;padding:22px 34px}
.presenter .bar{grid-column:1 / -1;grid-row:3}
.presenter .pv{grid-column:2;grid-row:1 / 3;display:flex;flex-direction:column;gap:16px;padding:20px;border-left:1px solid var(--line);background:#fff;overflow-x:hidden;overflow-y:auto}
.pv-top{display:grid;grid-template-columns:1fr 1fr;gap:10px}
.pv-top div{padding:14px 16px;border-radius:14px;background:var(--paper);display:flex;flex-direction:column;gap:8px}
.pv-top span{font:500 11.5px/1 var(--mono);letter-spacing:.08em;color:var(--ink-3)}
.pv-top b{font:700 34px/1 var(--display);letter-spacing:-.02em;font-variant-numeric:tabular-nums;color:var(--ink)}
.pv-top button{all:unset;cursor:pointer}
.pv-now{display:flex;flex-direction:column;gap:6px}
.pv-now span{font:500 12px/1.4 var(--mono);color:var(--blue)}
.pv-now b{font:700 21px/1.3 var(--sans);letter-spacing:-.02em}
.pv-now i{font:500 13.5px/1.4 var(--sans);font-style:normal;color:var(--ink-3)}
.pv-dots{display:flex;gap:5px}
.pv-dots em{width:22px;height:5px;border-radius:3px;background:var(--line-2)}
.pv-dots em.on{background:var(--blue)}
.pv-lab{font:600 11.5px/1 var(--mono);letter-spacing:.12em;color:var(--ink-3)}
.pv-box{position:relative;width:380px;height:214px;border-radius:12px;overflow:hidden;border:1px solid var(--line-2);background:#fff;flex:none}
.pv-stage{position:absolute;left:0;top:0;width:1280px;height:720px;transform:scale(.2953125);transform-origin:0 0;pointer-events:none}
.pv-stage .slide{visibility:visible;opacity:1;transition:none}
.pv-stage *,.pv-stage *::before,.pv-stage *::after{animation-duration:.001s !important;animation-delay:0s !important;animation-iteration-count:1 !important;transition:none !important}
.pv-end{position:absolute;inset:0;display:grid;place-items:center;font:600 16px/1 var(--sans);color:var(--ink-3);background:var(--paper)}
.pv-nt{font:600 16px/1.4 var(--sans);color:var(--ink-2)}
.pv-hint{margin-top:auto;font:500 12px/1.6 var(--sans);color:var(--ink-3)}
.toast{position:fixed;left:50%;bottom:74px;z-index:60;transform:translateX(-50%);padding:12px 18px;border-radius:12px;background:var(--navy);color:#fff;font:500 14px/1.45 var(--sans);max-width:560px;text-align:center;opacity:0;pointer-events:none;transition:opacity .3s}
.toast.on{opacity:1}
"""
_h = s.index("</style>")  # 머리의 첫 스타일 블록 끝(슬라이드 안 SVG에도 </style>이 있다)
s = s[:_h] + CSS + s[_h:]

# ── 메일 한 통의 여정 ─────────────────────────────
MF = [  # (아이콘, 들고 가는 모양, 역 이름, 역 설명)
    ("mail", "메일 1통", "메일", "뱅크샐러드 → Gmail"),
    ("find", "최신 1통", "메일 찾기", "읽기 권한만"),
    ("lock", "암호 zip", "암호 풀기", "서버에서 직접"),
    ("box", "zip", "다시 포장", "암호 없는 zip"),
    ("grid", "엑셀", "엑셀", "‘가계부 내역’"),
    ("rows", "지출 행", "골라내기", "지출만 · 이체 버림"),
    ("layers", "원장", "원장", "파일 기간만 교체"),
    ("phone", "새 요약", "앱으로", "새 요약 응답"),
]
X0, X1 = 60, 1076
XS = [round(X0 + i * (X1 - X0) / (len(MF) - 1)) for i in range(len(MF))]
st_html = "".join(f'<div class="mf-st" style="left:{x}px"><i></i><b>{t}</b><small>{sm}</small></div>' for x, (_, _, t, sm) in zip(XS, MF))
S_MAILFLOW = f"""
<!-- 5판: 메일 한 통의 여정 -->
<section class="slide" id="s-mailflow" data-title="메일 한 통의 여정" data-act="2막 · 뱅크샐러드 + 문자">
  <header class="hd"><div class="kicker rise">「뱅크샐러드 불러오기」 한 번 누르면</div><h2 class="h2 rise" style="--d:1">메일 한 통의 <span class="blue">여정</span></h2></header>
  <div class="mf fade" style="--d:2">
    <i class="mf-line"></i><i class="mf-fill"></i>
    {st_html}
    <div class="mf-obj" style="left:{XS[0]}px">{ico('mail')}<span>메일 1통</span></div>
  </div>
  <div class="mf-det rise" style="--d:4"><span class="lab">지금 모양</span><div class="tx"></div></div>
  <div class="mf-r rise" style="--d:5">
    <span class="slow">천천히 재생 중 · 실제로는</span>
    <div class="num">1.9<span class="u">초</span></div>
    <span class="lab">앱 버튼 → 새 요약</span>
  </div>
  <aside class="notes">
    <p>앞 장의 네 단계를, 메일 한 통을 따라가면서 다시 보겠습니다. 파란 상자가 들고 가는 물건의 <b>모양이 역마다 바뀝니다.</b></p>
    <p>메일 한 통이 Gmail API로 검색되고, 암호 zip이 풀리고, 다시 암호 없는 zip으로 포장됐다가, 엑셀이 되고, 지출 행만 골라져서, 원장의 그 기간을 통째로 갈아 끼웁니다. 마지막에 새 요약이 앱으로 돌아가요.</p>
    <p>화면에선 천천히 보여 드렸지만 실제로는 앱 버튼을 누르고 새 요약이 오기까지 <b>1.9초</b>입니다. 역마다 걸린 시간은 따로 재지 않았습니다.</p>
  </aside>
</section>
"""
sub("<!-- 17 이체 빼고 -->", S_MAILFLOW + "\n<!-- 17 이체 빼고 -->")

# ── AI가 금액을 지어내면? ─────────────────────────
S_AICHECK = """
<!-- 5판: AI가 금액을 지어내면? (만져 보는 장) -->
<section class="slide" id="s-aicheck" data-title="AI가 금액을 지어내면?" data-act="2막 · 뱅크샐러드 + 문자">
  <header class="hd"><div class="kicker rise">직접 골라 보기 · applyAiResult</div><h2 class="h2 rise" style="--d:1">AI가 금액을 <span class="blue">지어내면?</span></h2></header>
  <div class="ac-sms rise" style="--d:2">
    <div class="meta">규칙이 못 읽은 문자 · 원문</div>
    <pre class="ac-raw"></pre>
    <div class="cap">‘원’도 ‘승인’도 없는 가상의 바뀐 양식 — 테스트에 실제로 쓰는 문자</div>
  </div>
  <div class="ac-mid rise" style="--d:3" data-interactive>
    <span class="lab">AI가 이렇게 읽었다면?</span>
    <div class="ac-opts">
      <button type="button" data-case="0">제대로 읽음<small>12,000원</small></button>
      <button type="button" data-case="1">금액을 지어냄<small>13,000원</small></button>
    </div>
    <div class="ac-read"><span>AI가 읽은 금액</span><b class="ac-amt">12,000원</b></div>
  </div>
  <div class="ac-right rise" style="--d:4">
    <span class="lab">코드가 확인하는 것, 딱 하나</span>
    <div class="ac-q">그 금액이 <b>문자에 있나?</b></div>
    <div class="ac-v"></div>
  </div>
  <div class="ac-rule rise" style="--d:6"><b>규칙</b>문자에 없는 숫자는 버린다 — AI가 없는 지출을 지어내도 지출 기록에 못 들어온다</div>
  <aside class="notes">
    <p>앞 장에서 “판단은 코드가 한다”고 했는데, 직접 눌러 보겠습니다. 왼쪽은 규칙이 못 읽은 문자고, 가운데서 <b>AI가 어떻게 답했는지</b>를 고르면 오른쪽에서 코드가 확인합니다.</p>
    <p>제대로 읽으면 원장에 들어갑니다. <b>13,000원처럼 문자에 없는 금액</b>을 말하면 버립니다. 2천만원이 넘어도 버리고, 가게 이름을 지어내면 결제는 살리되 가게를 ‘가맹점 미상’으로 바꿉니다.</p>
    <p>마지막은 솔직하게 보여 드리는 약점입니다. 2,000원은 원문의 12,000 안에 들어 있어서 <b>통과해 버립니다.</b> 금액 검사가 부분 문자열 비교라서요. 다음에 숫자 경계를 보도록 고칠 부분입니다.</p>
  </aside>
</section>
"""
sub("<!-- 20 해외결제 -->", S_AICHECK + "\n<!-- 20 해외결제 -->")

# ── 부록: 자주 받을 질문 ─────────────────────────
ARROW = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12h14M13 6l6 6-6 6"/></svg>'
BACK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 14L4 9l5-5"/><path d="M4 9h11a5 5 0 0 1 0 10h-3"/></svg>'

QS = [
    dict(id="s-q1", title="Q. 돈은 얼마나 들어요?", short="한 달 2만원쯤",
         big="한 달 <b>2만원쯤</b>", p="서버 기본 요금, 문자 알림, 애플 개발자 등록이 거의 전부. 서버는 회사 업무 자동화와 같이 써서 따로 늘어난 건 거의 없다.",
         extra="""<div class="cost">
          <div class="a"><span>이 프로젝트 · 월</span><i style="--w:2.6%;--dl:.6s"></i><em>약 2만원</em></div>
          <div class="b"><span>CODEF 정식 서비스 · 월</span><i style="--w:100%;--dl:.9s"></i><em>800,000원</em></div>
        </div>""",
         rows=[("서버", "Railway 기본 요금 월 $5<small>카드로 약 7,600원(부가세 포함) · 9월 USD 22.12는 회사 업무 자동화를 늘려서</small>"),
               ("고정", "문자 알림 월 1,500원 · 애플 개발자 연 $99<small>$99를 달로 나누면 약 1.1만원</small>"),
               ("AI · 무료", "AI는 규칙이 못 읽은 문자만 · 드물게 한 번<small>Gmail API · 아이폰 단축어 · 뱅크샐러드 내보내기는 무료</small>"),
               ("안 쓴 것", "CODEF 정식 서비스 월 80만원<small>‘월 80만원’ 장에서 뒤집은 결정</small>")],
         weak="서버를 업무 자동화와 같이 써서, 이 프로젝트만 쓴 사용량은 따로 나눠 볼 수 없다",
         notes=["가장 많이 받는 질문부터요. 한 달에 <b>2만원쯤</b> 듭니다.",
                "서버는 Railway 기본 요금이 월 5달러, 카드로는 7,600원쯤이에요. 원래 회사 업무 자동화용으로 쓰던 서버에 얹어서, 이 프로젝트 때문에 늘어난 건 거의 없습니다. 9월에 3만원쯤 나온 건 제가 <b>회사 업무 자동화를 여러 개 더 올려서</b>예요.",
                "여기에 결제 문자 알림이 월 1,500원, 애플 개발자 등록이 1년에 99달러라 달로 치면 1만원쯤이고요. AI는 못 읽은 문자만 보내서 드물게 한 번, 나머지는 무료입니다. 처음 알아본 CODEF 정식 서비스가 <b>월 80만원</b>이었으니까, 막대로 보면 이 정도 차이예요."]),
    dict(id="s-q2", title="Q. 금융 정보는 안전해요?", short="카드사 비밀번호는 아무 데도 안 맡긴다",
         big="카드사 비밀번호는<br><b>아무 데도</b> 안 맡긴다", p="CODEF를 그만두면서 금융사 로그인이 통째로 사라졌다. 남은 건 메일 읽기 권한과 결제 문자뿐.",
         extra="",
         rows=[("Gmail", "읽기 권한(gmail.readonly)만<small>기본 노드는 쓰기 권한까지 요구해서 HTTP로 직접</small>"),
               ("입구", "웹훅 다섯 개 전부 Bearer 토큰<small>토큰이 없으면 401</small>"),
               ("비밀값", "zip 비밀번호·API 키는 n8n 설정·자격증명에만<small>코드·git·이 발표자료엔 없다</small>"),
               ("AI로 가는 것", "규칙이 못 읽은 결제 문자 원문만<small>광고·정상 양식은 보내지 않는다</small>")],
         weak="토큰 하나가 일곱 군데(n8n 다섯 노드·앱·단축어)에 복제 — 바꿀 땐 전부",
         notes=["보안 질문입니다. 가장 큰 변화는 <b>카드사 비밀번호를 아무 데도 맡기지 않게 된 것</b>이에요. CODEF 시절엔 카드사 로그인 정보를 넘겨야 했는데, 뱅크샐러드 메일과 문자로 바꾸면서 그게 통째로 사라졌습니다.",
                "Gmail은 읽기 권한만 줬고, 서버의 입구 다섯 개는 전부 토큰이 있어야 열립니다. zip 비밀번호나 API 키는 n8n 설정에만 있고 코드나 git에는 없어요. AI로 가는 건 규칙이 못 읽은 결제 문자 원문뿐입니다.",
                "약점도 있습니다. 앱 토큰 하나가 <b>일곱 군데에 복제</b>돼 있어서, 바꿀 땐 전부 바꿔야 해요."]),
    dict(id="s-q3", title="Q. 왜 서버까지 뒀어요?", short="계산은 한 곳, 화면은 여러 곳",
         big="계산은 <b>한 곳</b>,<br>화면은 여러 곳", p="폰 안에서만으로는 문자도 메일도 읽을 수 없었다.",
         extra="",
         rows=[("문자", "아이폰 앱은 문자를 못 읽는다<small>단축어 자동화가 받은 문자를 서버로 보낸다</small>"),
               ("메일", "Gmail 검색 → 암호 zip → 엑셀은 서버의 일"),
               ("위젯", "위젯은 잠깐씩만 깨어난다<small>계산이 끝난 숫자 하나만 받아서 그린다 · 1시간 간격 + 결제 직후</small>"),
               ("원장", "13개월 원장이 한 곳에<small>앱·위젯·목업이 언제나 같은 숫자</small>")],
         weak="대신 서버 하나가 멈추면 새 숫자도 같이 멈춘다",
         notes=["“폰에서 다 하면 되지 않냐”는 질문도 많을 것 같아요. 답은 <b>폰 안에서는 재료를 못 구해서</b>입니다.",
                "아이폰 앱은 문자를 읽을 수 없어서 단축어 자동화가 대신 서버로 보내 줍니다. 메일 검색이나 암호 zip, 엑셀도 서버에서 하는 게 맞았고요. 위젯은 잠깐씩만 깨어나기 때문에 계산이 끝난 숫자 하나만 받아서 그립니다.",
                "그래서 계산은 한 곳, 화면은 여러 곳입니다. 앱이든 위젯이든 목업이든 <b>같은 원장에서 나온 같은 숫자</b>를 보여 줘요. 대가는 서버가 멈추면 새 숫자도 멈춘다는 것."]),
    dict(id="s-q4", title="Q. 문자가 빠지면요?", short="빠른 층이 놓쳐도 정확한 층이 메운다",
         big="빠른 층이 놓쳐도<br><b>정확한 층</b>이 메운다", p="문자는 빠르지만 빠질 수 있고, 뱅크샐러드는 느리지만 빠짐없다.",
         extra="",
         rows=[("메우기", "다음 불러오기 때 그 기간을 통째로 교체<small>빠진 결제도 뱅크샐러드 쪽으로 들어온다</small>"),
               ("흔적", "버린 문자도 원문과 이유가 남는다<small>수집함 최근 200개 — 조사의 출발점</small>"),
               ("경고", "내보내기가 7일 넘게 없으면 위젯에 ⚠"),
               ("새 카드", "카드사·은행을 바꾸면 발신처 조건부터 넓힌다<small>다른 회사 이름을 흉내 낸 스팸을 막으려고 좁혀 둠</small>")],
         weak="불러오기 1~2초 도중 문자가 오면 덮어써질 수 있다 — 드물어서 감수, 다음 내보내기 때 복구",
         notes=["문자가 빠지면 어떻게 되냐는 질문입니다. 이게 2막에서 말한 <b>두 층 구조</b>의 이유예요.",
                "문자가 빠져도 다음에 뱅크샐러드를 불러오면 그 기간을 통째로 갈아 끼우니까 빠진 결제도 들어옵니다. 버린 문자는 원문과 버린 이유가 수집함에 남아서, “왜 반영이 안 됐지?” 할 때 거기서부터 봅니다. 내보내기를 일주일 넘게 안 하면 위젯에 경고가 뜨고요.",
                "알려진 구멍도 하나 있습니다. 불러오기가 도는 1~2초 사이에 문자가 오면 서로 덮어써서 그 문자를 잃을 수 있어요. 확률이 낮아서 감수하고 있고, <b>다음 내보내기 때 메워집니다.</b>"]),
    dict(id="s-q5", title="Q. Claude Code와 어떻게 일했어요?", short="나는 정하고, Claude는 만들고 확인했다",
         big="나는 <b>정하고</b>,<br>Claude는 만들고 확인했다", p="개발은 처음이었다. 한 달, 15개 세션.",
         extra="",
         rows=[("이어 가기", "문서 세 개가 세션 사이를 잇는다<small>HANDOFF(지금 상태) · CLAUDE.md(규칙) · HISTORY(경위)</small>"),
               ("화면", "목업으로 먼저 보고 확정 → Swift로, 모아서 배포"),
               ("라이브", "바뀔 부분부터 확인하고 반영<small>회사 자동화와 같은 서버 · 비밀값은 채팅에 안 붙인다</small>"),
               ("검증", "테스트 91개 + 실제 숫자를 폰 화면과 대조")],
         weak="에러 없이 틀린 숫자는 결국 내 눈으로 봐야 잡혔다 — ‘에러 없는 버그 여섯’",
         notes=["마지막으로 Claude Code와 어떻게 일했냐는 질문입니다. 한 줄로 하면 <b>저는 정하고, Claude는 만들고 확인했습니다.</b> 무엇을 지출로 셀지, 고정비가 뭔지, 받은 돈은 어떻게 뺄지는 전부 제가 정했어요.",
                "세션이 바뀌어도 이어지도록 문서 세 개를 계속 갱신했고, 화면은 목업으로 먼저 보고 확정한 다음 앱으로 옮겼습니다. 실제 서버를 건드릴 때는 바뀔 부분부터 확인하고 반영했고요.",
                "그래도 에러 없이 틀린 숫자는 결국 <b>제가 폰에서 보고</b> 잡은 경우가 많았습니다. 4막의 ‘에러 없는 버그 여섯’이 그 얘기였어요."]),
]

qa_rows = "".join(
    f'<button type="button" data-go="{q["id"]}" class="rise" style="--d:{i + 2}"><span class="n">Q{i + 1}</span><b>{q["title"][3:]}</b><small>{q["short"]}</small>{ARROW}</button>'
    for i, q in enumerate(QS))
APPX = f"""
<!-- 5판 부록: 자주 받을 질문 -->
<section class="slide" id="s-qa" data-title="자주 받을 질문" data-act="부록">
  <header class="hd"><div class="kicker rise">부록 · 질문이 나오면</div><h2 class="h2 rise" style="--d:1">자주 받을 <span class="blue">질문 다섯</span></h2></header>
  <div class="qa-list" data-interactive>{qa_rows}</div>
  <aside class="notes">
    <p>질문 시간용 부록입니다. 질문이 나오면 해당 줄을 눌러서 바로 그 장으로 갑니다. 각 장 왼쪽 아래 「질문 목록」으로 여기로 돌아옵니다.</p>
  </aside>
</section>
"""
for i, q in enumerate(QS):
    rows = "".join(f'<div class="qr rise" style="--d:{j + 3}"><span class="k">{k}</span><span class="t">{t}</span></div>' for j, (k, t) in enumerate(q["rows"]))
    notes = "".join(f"<p>{n}</p>" for n in q["notes"])
    APPX += f"""
<section class="slide qa" id="{q['id']}" data-title="{q['title']}" data-act="부록">
  <header class="hd"><div class="kicker rise">부록 · Q{i + 1} / {len(QS)}</div><h2 class="h2 rise" style="--d:1">{q['title']}</h2></header>
  <div class="qa-ans rise" style="--d:2"><span class="lab">짧게 답하면</span><div class="big">{q['big']}</div><p>{q['p']}</p>{q['extra']}</div>
  <div class="qa-rows">{rows}</div>
  <div class="qa-weak rise" style="--d:8"><b>남은 약점</b>{q['weak']}</div>
  <button type="button" class="qa-back" data-go="s-qa">{BACK}질문 목록</button>
  <aside class="notes">{notes}</aside>
</section>
"""
sub("</div>\n</main>", APPX + "\n</div>\n</main>")
sub("<p>들어 주셔서 감사합니다. <b>질문 받겠습니다.</b></p>",
    "<p>들어 주셔서 감사합니다. <b>질문 받겠습니다.</b></p>\n    <p>(→ 한 번 더 넘기면 자주 받을 질문 목록. 줄을 누르면 그 답으로 바로 갑니다.)</p>")

# ── 발표자 화면: 막대 버튼 · 도움말 · 옆 칸 ────────
sub('<button type="button" id="laserBtn"', '<button type="button" id="presBtn" class="hide-s" aria-pressed="false">발표자 <kbd>P</kbd></button>\n  <button type="button" id="laserBtn"')
sub("<dt><kbd>F</kbd></dt><dd>전체 화면</dd>",
    "<dt><kbd>P</kbd></dt><dd>발표자 화면 — 새 창에 다음 장 미리보기 · 큰 대사 · 시계 (두 창이 같이 넘어감)</dd><dt><kbd>F</kbd></dt><dd>전체 화면</dd>")
sub('<nav class="bar" id="bar"', """<aside class="pv" id="pv" aria-label="발표자 화면">
  <div class="pv-top"><div><span>지난 시간</span><button type="button" id="pvTimer" title="눌러서 0으로"><b>00:00</b></button></div><div><span>지금</span><b id="pvClock">--:--</b></div></div>
  <div class="pv-now"><span id="pvNum"></span><b id="pvTitle"></b><div class="pv-dots" id="pvDots"></div></div>
  <span class="pv-lab" id="pvNextLab">다음 화면</span>
  <div class="pv-box"><div class="pv-stage" id="pvStage"></div></div>
  <div class="pv-nt" id="pvNextTitle"></div>
  <p class="pv-hint">이 창에서 넘겨도 발표 창이 같이 넘어갑니다. → 다음 · ← 이전 · P 이 배치 켜고 끄기</p>
</aside>
<nav class="bar" id="bar\"""")

JS = r"""
  // ══ 5판: 메일 한 통의 여정 ══
  var MF = __MF__;
  var MFX = __MFX__;
  var MFTX = [
    '뱅크샐러드 앱에서 ‘엑셀 내보내기’를 누르면 Gmail로 암호 zip이 붙은 메일이 온다. <em>메일 제목</em>에서 내보낸 시각을 읽는다.',
    'Gmail에서 <em>가장 최근 한 통만</em> 찾는다. 권한은 <em>읽기만</em> — 메일을 지우거나 보낼 수 없다.',
    '첨부 <code>김일섭님_2025-09-27~2026-09-27.zip</code> — <em>파일 이름에서 기간</em>을 읽고, 암호는 서버 안에서 직접 푼다.',
    '함정 — 엑셀 파일도 사실 zip이라 그대로 넘기면 <s>빈 결과</s>. <em>암호 없는 zip으로 다시 싸서</em> 넘긴다.',
    '엑셀에서 <em>‘가계부 내역’ 시트</em>의 행을 읽는다. 날짜와 시간은 엑셀식 숫자로 와서 날짜로 바꾼다.',
    '<em>타입=지출</em>만 센다. 이체는 버리고(페이 충전까지 세면 두 번 센다), 내 지갑 충전은 지출로 와도 뺀다. 들어온 돈은 「받은 돈」 목록으로 따로.',
    '파일 기간 안은 <em>통째로 교체</em>, 밖은 그대로 — 13개월 보관.<div class="mf-tl"><span style="flex:1">기간 밖 · 유지</span><span class="new" style="flex:8">파일 기간 · 새 행으로 교체</span></div>',
    '<em>새 요약</em>을 계산해서 앱으로 돌려준다. 새 메일이 아직 안 왔으면 “아직 없어요”라고 알려 준다.'
  ];
  hooks['s-mailflow'] = {
    enter: function(s){
      var st = $$('.mf-st', s), obj = $('.mf-obj', s), fill = $('.mf-fill', s), tx = $('.mf-det .tx', s), n = MF.length, i = -1;
      function show(j){
        st.forEach(function(e, k){ e.classList.toggle('done', k < j); e.classList.toggle('now', k === j); });
        obj.style.left = MFX[j] + 'px';
        fill.style.width = (MFX[j] - MFX[0]) + 'px';
        obj.innerHTML = '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">' + MF[j][0] + '</svg><span>' + MF[j][1] + '</span>';
        obj.classList.remove('morph'); void obj.offsetWidth; obj.classList.add('morph');
        tx.innerHTML = MFTX[j]; tx.classList.remove('in'); void tx.offsetWidth; tx.classList.add('in');
        s.classList.toggle('fin', j === n - 1);
      }
      function tick(){
        i++;
        if (i >= n) { s._mt = setTimeout(function(){ i = -1; tick(); }, 2600); return; }
        show(i); s._mt = setTimeout(tick, i === n - 1 ? 2400 : 1250);
      }
      clearTimeout(s._mt);
      if (reduce) { show(n - 1); return; }
      show(0); i = 0; s._mt = setTimeout(tick, 1600);
    },
    leave: function(s){ clearTimeout(s._mt); }
  };

  // ══ 5판: AI가 금액을 지어내면? (worker/src/sms.js applyAiResult와 같은 검사) ══
  var AC_RAW = '[Web발신]\n현대카드 사용알림\n김*섭님\n09/25 12:30\n12,000 일시불\n스타벅스';
  var AC_CASES = [{ amount: 12000 }, { amount: 13000 }];
  function esc(t){ return String(t).replace(/[&<>]/g, function(c){ return { '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]; }); }
  function markRaw(ranges){
    // ranges: [[start, end, cls]] (원문 기준 위치)
    ranges.sort(function(a, b){ return a[0] - b[0]; });
    var out = '', p = 0;
    ranges.forEach(function(r){ out += esc(AC_RAW.slice(p, r[0])) + '<mark' + (r[2] ? ' class="' + r[2] + '"' : '') + '>' + esc(AC_RAW.slice(r[0], r[1])) + '</mark>'; p = r[1]; });
    return out + esc(AC_RAW.slice(p));
  }
  function digitHit(n){
    // 쉼표·공백을 뺀 원문에서 금액 숫자를 찾고, 원문 위치로 되돌린다
    var map = [], dg = '';
    for (var k = 0; k < AC_RAW.length; k++) { if (!/[,\s]/.test(AC_RAW[k])) { map.push(k); dg += AC_RAW[k]; } }
    var at = dg.indexOf(String(n)); if (at < 0) return null;
    return [map[at], map[at + String(n).length - 1] + 1];
  }
  hooks['s-aicheck'] = {
    enter: function(s){
      var raw = $('.ac-raw', s), bts = $$('.ac-opts button', s), q = $('.ac-q', s), amt = $('.ac-amt', s), v = $('.ac-v', s);
      function pick(ci){
        (s._at || []).forEach(clearTimeout); s._at = [];
        var c = AC_CASES[ci], hit = digitHit(c.amount);
        bts.forEach(function(b){ b.setAttribute('aria-pressed', +b.dataset.case === ci ? 'true' : 'false'); });
        amt.textContent = fmt(c.amount) + '원';
        raw.innerHTML = esc(AC_RAW); q.className = 'ac-q'; v.className = 'ac-v'; v.innerHTML = '';
        s._at.push(setTimeout(function(){
          if (hit) {
            raw.innerHTML = markRaw([[hit[0], hit[1], '']]);
            q.className = 'ac-q ok';
            v.className = 'ac-v pass'; v.innerHTML = '<b>있다 → 지출 기록에 들어감</b><span>문자 속 ' + fmt(c.amount) + '과 같은 숫자</span>';
          } else {
            q.className = 'ac-q no';
            v.className = 'ac-v drop'; v.innerHTML = '<b>없다 → 버림</b><span>문자 어디에도 ' + fmt(c.amount) + '이 없다 — 지어낸 숫자</span>';
          }
          s._at.push(setTimeout(function(){ v.classList.add('in'); }, 30));
        }, reduce ? 0 : 700));
      }
      bts.forEach(function(b){ b.onclick = function(e){ e.stopPropagation(); clearInterval(s._ai); pick(+b.dataset.case); b.blur(); }; });
      pick(0);
      // 손대기 전엔 두 경우를 번갈아 보여 준다
      var ai = 0;
      clearInterval(s._ai); if (!reduce) s._ai = setInterval(function(){ pick(++ai % 2); }, 3800);
    },
    leave: function(s){ clearInterval(s._ai); (s._at || []).forEach(clearTimeout); }
  };

  // ══ 5판: 부록 — 목록에서 그 질문으로, 각 장에서 목록으로 ══
  $$('[data-go]', deck).forEach(function(b){
    b.addEventListener('click', function(e){
      e.stopPropagation();
      var t = document.getElementById(b.dataset.go); if (t) go(slides.indexOf(t), 0);
      b.blur();
    });
  });

  // ══ 5판: 발표자 화면 ══
  var PRES = /^#p\d/.test(location.hash || '');
  var pvStage = $('#pvStage'), pvTimerB = $('#pvTimer b'), pvClock = $('#pvClock'), presBtn = $('#presBtn');
  var toastEl = document.createElement('div'); toastEl.className = 'toast'; document.body.appendChild(toastEl);
  function toast(t){ toastEl.textContent = t; toastEl.classList.add('on'); clearTimeout(toastEl._t); toastEl._t = setTimeout(function(){ toastEl.classList.remove('on'); }, 3600); }
  function setPresenter(on){ app.classList.toggle('presenter', on); presBtn.setAttribute('aria-pressed', on ? 'true' : 'false'); if (on) { startTimer(); updatePv(); } setTimeout(fit, 0); }
  function openPresenter(){
    if (PRES) { setPresenter(!app.classList.contains('presenter')); return; }
    var w = null;
    try { w = window.open(location.href.split('#')[0] + '#p' + (cur + 1) + (step ? '-' + step : ''), 'expense-presenter', 'width=1280,height=800'); } catch (e) { w = null; }
    if (!w) { setPresenter(!app.classList.contains('presenter')); toast('새 창을 열 수 없는 환경이라 이 창을 발표자 배치로 바꿨어요. P를 한 번 더 누르면 돌아옵니다.'); }
  }
  presBtn.addEventListener('click', function(){ openPresenter(); presBtn.blur(); });
  $('#pvTimer').addEventListener('click', function(){ t0 = Date.now(); timerEl.textContent = '00:00'; pvTimerB.textContent = '00:00'; });
  setInterval(function(){
    if (!app.classList.contains('presenter')) return;
    pvTimerB.textContent = timerEl.textContent;
    var d = new Date(); pvClock.textContent = pad(d.getHours()) + ':' + pad(d.getMinutes());
  }, 500);
  function updatePv(){
    if (!app.classList.contains('presenter')) return;
    var s = slides[cur], st = stepsOf(s), inSlide = st && step < st;
    $('#pvNum').textContent = pad(cur + 1) + ' / ' + N + (s.dataset.act ? ' · ' + s.dataset.act : '');
    $('#pvTitle').textContent = s.dataset.title;
    var dots = ''; for (var k = 0; k <= st; k++) dots += '<em' + (k <= step ? ' class="on"' : '') + '></em>';
    $('#pvDots').innerHTML = st ? dots : '';
    var src = inSlide ? s : slides[cur + 1];
    pvStage.innerHTML = '';
    $('#pvNextLab').textContent = inSlide ? '다음 · 이 장의 다음 내용' : '다음 화면';
    if (!src) { pvStage.innerHTML = '<div class="pv-end" style="font-size:54px">마지막 장</div>'; $('#pvNextTitle').textContent = '질문 받기'; return; }
    var c = src.cloneNode(true);
    c.classList.add('on'); c.removeAttribute('aria-hidden'); c.inert = true; c.setAttribute('aria-hidden', 'true');
    var nk = inSlide ? step + 1 : 0;
    $$('[data-step]', c).forEach(function(el){ el.classList.toggle('shown', nk >= +el.dataset.step); });
    $$('[data-step-out]', c).forEach(function(el){ el.classList.toggle('gone', nk >= +el.dataset.stepOut); });
    c.dataset.cur = nk;
    $$('[data-count]', c).forEach(function(el){ el.textContent = fmt(parseFloat(el.dataset.count), +(el.dataset.dec || 0)); });
    pvStage.appendChild(c); svgs(c, false);
    $('#pvNextTitle').textContent = inSlide ? s.dataset.title + ' · ' + (step + 2) + '/' + (st + 1) : pad(cur + 2) + ' · ' + src.dataset.title;
  }
"""
mf_js = "[" + ",".join('["%s","%s"]' % (I[k].replace('"', '\\"'), form) for k, form, _, _ in MF) + "]"
JS = JS.replace("__MF__", mf_js).replace("__MFX__", str(XS))
sub("  function svgs(s, run){", JS + "\n  function svgs(s, run){")

# 발표자 창은 주소를 #p번호로 유지하고, 쪽이 바뀔 때마다 옆 칸을 새로 그린다
sub("try { history.replaceState(null, '', '#' + (cur + 1) + (step ? '-' + step : '')); } catch (e) {}",
    "try { history.replaceState(null, '', '#' + (PRES ? 'p' : '') + (cur + 1) + (step ? '-' + step : '')); } catch (e) {}\n    updatePv();")
sub("function fromHash(){ var m = /^#(\\d+)(?:-(\\d+))?$/.exec",
    "function fromHash(){ var m = /^#p?(\\d+)(?:-(\\d+))?$/.exec")
# 새로 열린 발표자 창이 인사하면 발표 창이 지금 쪽을 알려 준다
sub("if (d && d.t === 'go') go(d.i, d.k, true); };",
    "if (d && d.t === 'go') go(d.i, d.k, true); else if (d && d.t === 'hello' && !PRES) send(); };")
sub("    else if (k === '?' || k === 'h' || k === 'H' || k === 'ㅗ') toggleHelp();",
    "    else if (k === 'p' || k === 'P' || k === 'ㅔ') openPresenter();\n    else if (k === '?' || k === 'h' || k === 'H' || k === 'ㅗ') toggleHelp();")
sub("  window.addEventListener('hashchange',",
    "  if (PRES) { setPresenter(true); document.title = '발표자 · ' + document.title; if (bc) try { bc.postMessage({ t: 'hello' }); } catch (e) {} }\n  window.addEventListener('hashchange',")
sub("한글 입력 중이면 ㅜ·ㅐ·ㅣ·ㅠ·ㄱ·ㄹ도", "한글 입력 중이면 ㅜ·ㅐ·ㅣ·ㅠ·ㄱ·ㄹ·ㅔ도")

(HERE / "deck-v5.html").write_text(s, encoding="utf-8")  # build_v6.py가 이걸 정리해 deck.html을 만든다
print("slides:", s.count('<section class="slide'), "bytes:", len(s.encode("utf-8")))
