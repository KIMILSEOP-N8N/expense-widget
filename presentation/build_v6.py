# -*- coding: utf-8 -*-
"""발표자료 정리판: deck-v5.html → deck.html(본편) + deck-removed.html(뺀 장면 모음)

사용자 요청(2026-09-27, 5판을 보고):
- 6·11·12·15·30·31·32·41·42번 장은 필요 없다 → 본편에서 빼고, 뺀 장만 모은 파일을 따로 만들어 나중에 다시 볼 수 있게
- 14번 타임라인(한 달, 15개 세션)은 내용은 그대로, 순서만 다시 → 4막 첫 장(지금까지를 날짜로 돌아보기)으로
- '원장'은 어려운 말이라 '지출 기록'으로
- 2차(같은 날, "자연스러운 발표" 검토 후 "전부 반영"): 목차를 '세 번 막혔다'에 합침(답은 각 막에서), 설명 장 + 눌러 보는 장이
  겹치던 5쌍은 눌러 보는 장만 남김, 라이브 규칙은 '목업 먼저'에 한 문단, '다음에 할 것'은 부록 끝,
  막 구분 장의 '위젯 숫자' → '이번 달 지출'(실제 위젯은 월세 제외라 숫자가 다름), 대사를 입말로
(4번 장 실제 폰 화면·CODEF 고른 이유·'감기오늘' 빼기는 각 장의 원본(build_v4.py·deck-v2.html·build_v3.py)에서 고쳤다)

다시 만들려면: python3 build_v3.py && python3 build_v4.py && python3 build_v5.py && python3 build_v6.py
뺀 장을 되살리려면 REMOVE에서 id를 지우면 된다.
"""
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
src = (HERE / "deck-v5.html").read_text(encoding="utf-8")

# 5판 기준 번호: 6 s-now · 11 s-split · 12 s-cancel · 15 s-docs · 30 s-gen · 31 s-hooks · 32 s-json · 41 s-proj · 42 s-projlab
REMOVE = ["s-now", "s-split", "s-cancel", "s-docs", "s-gen", "s-hooks", "s-json", "s-proj", "s-projlab",
          # 2차: 목차(→ '세 번 막혔다'), 겹치는 설명 장 5개(→ 눌러 보는 장), 라이브 규칙(→ '목업 먼저')
          "s-acts", "s-sms", "s-mail", "s-ai", "s-merge", "s-back", "s-safe",
          # 3차: '네 막, 세 번 막혔다' — 세 번째 막힘이 계속 어색해서 사용자가 장째 빼기로(5번 장이 1막으로 넘어가는 다리 역할)
          "s-walls",
          # 4차: 'AI가 금액을 지어내면?' — 쉽게 줄여도 어렵다며 사용자가 빼기로(13번 장 대사에 한 줄로 남김)
          "s-aicheck",
          # 5차: '설명은 빼고 숫자만' — 사용자 "필요 없을 듯"
          "s-less",
          # 6차: 타임라인(한 달, 15개 세션) — 사용자 "세션은 별로 안 궁금할 듯, 준비한 것 얘기가 좋겠다" → 4막 첫 장을 '만들기 전에 준비한 것'으로
          "s-month",
          # 7차: '배운 것 여섯' — 사용자 "필요 없음"
          "s-learn",
          # 8차: 부록 전부(자주 받을 질문 목록·Q1~Q5·다음에 할 것) — 사용자 "질문 내용 안 보여줄 거임"
          "s-qa", "s-q1", "s-q2", "s-q3", "s-q4", "s-q5", "s-next"]


def span(s, sid):
    """<section ... id="sid"> ~ </section> (앞의 주석 한 줄까지)"""
    a = s.index(f'<section class="slide')
    m = re.search(r'(<!--[^\n]*-->\n)?<section class="slide[^"]*" id="' + re.escape(sid) + '"', s)
    assert m, sid
    b = s.index("</section>", m.start()) + len("</section>\n")
    return m.start(), b


def cut(s, sid):
    a, b = span(s, sid)
    return s[:a] + s[b:], s[a:b]


def all_ids(s):
    return re.findall(r'<section class="slide[^"]*" id="([^"]+)"', s)


# ── 본편 ──
main = src
for sid in REMOVE:
    main, _ = cut(main, sid)

# ── 2차 정리: 장 합치기·순서·입말로 다듬기 ──
def in_sec(s, sid, a, b):
    x, y = span(s, sid)
    t = s[x:y]
    assert t.count(a) == 1, (sid, t.count(a), a[:60])
    return s[:x] + t.replace(a, b) + s[y:]


def set_notes(s, sid, paras):
    x, y = span(s, sid)
    body = "\n    ".join(f"<p>{p}</p>" for p in paras)
    t = re.sub(r'<aside class="notes">.*?</aside>', lambda m: f'<aside class="notes">\n    {body}\n  </aside>', s[x:y], count=1, flags=re.S)
    return s[:x] + t + s[y:]


main = main.replace("</style>", """
/* 2차 정리: '세 번 막혔다'가 목차를 겸한다 — 답은 각 막에서 */
#s-walls .wl .wl-c{min-height:318px}
#s-walls .wl-go{margin-top:auto;padding-top:14px;border-top:1px dashed var(--line-2);font:600 14px/1 var(--mono);letter-spacing:.04em;color:var(--blue)}
#s-walls .wl-acts{position:absolute;left:72px;right:72px;top:604px;display:flex;align-items:center;gap:10px;flex-wrap:wrap}
#s-walls .wl-acts span{font:600 14px/1 var(--sans);color:var(--ink-2);padding:9px 13px;border-radius:999px;background:var(--paper);border:1px solid var(--line)}
#s-walls .wl-acts span b{font:600 12px/1 var(--mono);color:var(--blue);margin-right:6px}
#s-walls .wl-acts i{font-style:normal;color:var(--ink-4)}
#s-flow .fl-safe{position:absolute;left:72px;right:72px;bottom:22px;font:500 14.5px/1.5 var(--sans);color:var(--ink-3)}
#s-flow .fl-safe b{color:var(--ink-2)}
#s-months .phone,#s-less .phone{--w:260px !important;top:100px !important;left:898px !important}
#s-fixed .phone{--w:272px !important;top:74px !important}
</style>""", 1)

# 막 구분 장: '위젯이 보여준 숫자'는 실제 위젯(월세·관리비 제외)과 달라서 '이번 달 지출'로
main = main.replace("그때 위젯이 보여준 숫자", "그때 이번 달 지출").replace("이때 위젯 숫자는", "이때 이번 달 지출은").replace("지금 위젯 숫자는", "지금 이번 달 지출은")
main = in_sec(main, "s-act2", '<div class="q">느린 일은 서버가 미리, 화면은 완성품만</div>', '<div class="q">가져올 길이 먼저, 숫자는 원 단위까지</div>')
main = set_notes(main, "s-act2", ["1막에서 얻은 건 한 줄입니다. <b>가져올 길이 먼저, 숫자는 원 단위까지 맞춘다.</b> 그때 이번 달 지출은 166만 993원이었어요.",
                                  "2막, 뱅크샐러드와 결제 문자로 바꾼 뒤의 구조입니다."])

# 설명 장을 빼면서, 남긴 눌러 보는 장이 설명까지 맡는다
main = set_notes(main, "s-journey", [
    "먼저 아래쪽, 빠른 층을 문자 한 통으로 따라가 보겠습니다. 규칙으로 못 읽는 문자만 AI에게 넘기는데, AI가 읽은 금액도 <b>원래 문자에 진짜 있는 숫자일 때만</b> 믿습니다. 없는 지출을 지어내지 못하게요.",
    "아래는 실제 현대카드 양식인데 날짜와 시각이 없습니다. 현대카드는 올해에만 양식을 세 번 바꿨어요. 그래서 몇 번째 줄인지가 아니라 <b>줄의 모양</b>으로 읽습니다. (→) 금액처럼 생긴 줄에서 1,500원을, 가게 이름처럼 생긴 줄에서 가게를 뽑고, 누적 금액 줄은 결제액으로 읽지 않습니다. 날짜가 없으면 문자를 받은 시각을 쓰고 추정이라고 표시해 둡니다.",
    "광고나 인증번호 같은 문자는 거르고, 카드사 이름이 없는 문자는 스팸으로 봅니다. 버린 문자도 이유와 함께 최근 200개를 남겨 둬서, 반영이 안 됐다고 하면 거기서부터 봅니다."])
main = in_sec(main, "s-mailflow", '<div class="kicker rise">「뱅크샐러드 불러오기」 한 번 누르면</div>', '<div class="kicker rise">정확한 층 · 「뱅크샐러드 불러오기」 한 번 누르면</div>')
main = set_notes(main, "s-mailflow", [
    "이번엔 위쪽, 정확한 층을 메일 한 통으로 따라가 보겠습니다. 앱에서 「뱅크샐러드 불러오기」를 누르면 시작돼요. 파란 상자가 들고 가는 물건의 <b>모양이 역마다 바뀝니다.</b>",
    "서버는 Gmail에서 최신 메일 한 통만 찾습니다. 권한은 읽기만 줬어요. 첨부된 암호 zip을 푸는데, 함정이 하나 있었습니다. 엑셀 파일도 사실 zip이라 그대로 넘기면 빈 결과가 나와요. 그래서 암호 없는 zip으로 한 번 더 싸서 넘깁니다.",
    "엑셀에서 지출 행만 골라서 파일 기간만큼 지출 기록을 통째로 갈아 끼우고, 새 요약이 앱으로 돌아갑니다. 화면에선 천천히 보여 드렸지만 실제로는 버튼을 누르고 <b>1.9초</b>예요."])
main = in_sec(main, "s-pair", '<div class="kicker rise">merge.js가 하는 일을 장면으로</div>', '<div class="kicker rise">“중복 계산되진 않겠지?”</div>')
main = set_notes(main, "s-pair", [
    "여기서 제가 던진 질문이 하나 있었습니다. <b>“문자와 뱅크샐러드가 중복 계산되진 않겠지?”</b> 같은 결제가 양쪽에 다 들어오니까요. 장면으로 보겠습니다. 위는 뱅크샐러드, 아래는 결제 문자, 파란 점선이 뱅크샐러드를 내보낸 시각입니다.",
    "(→) 내보내기 기간 안에서는 뱅크샐러드가 정답입니다. 금액이 같고 날짜가 하루 안쪽인 문자는 짝을 지어서 버립니다. 쿠팡 27,600원, 월세 60만원이 그렇게 빠집니다.",
    "(→) 까다로운 건 금액이 다른 경우예요. 계좌에서 카카오페이로 64,290원을 충전했는데, 뱅크샐러드에는 실제 결제인 69,000원으로 보입니다. 짝이 안 지어지니 내보내기 전의 충전 문자는 그냥 버립니다. 반대로 내보낸 뒤에 온 스타벅스 문자는 아직 뱅크샐러드에 안 올라온 거라 남겨 두고, 다음 내보내기 때 정리됩니다.",
    "체크카드처럼 카드 문자와 은행 문자가 같이 오는 경우도, 같은 금액에 같은 날 5분 안이면 하나만 셉니다."])
main = in_sec(main, "s-backlab", '<div class="kicker rise">눌러 보세요 · 9/27 실제 입금</div>', '<div class="kicker rise">“친구 몫까지 결제했다면?” · 체크해 보면</div>')
main = set_notes(main, "s-backlab", [
    "친구 몫까지 결제하고 나중에 돈을 돌려받으면, 그만큼은 제 지출이 아니죠. 그런데 환불이나 월급도 똑같이 입금이라 <b>자동으로 빼면 위험</b>했습니다. 그래서 입금 목록에서 제가 체크한 것만 뺍니다.",
    "눌러 보겠습니다. 9월 27일의 실제 입금이에요. 체크 안 한 상태의 이번 달 지출은 <b>227만 3,200원</b>. 5만원과 7만 5천원을 체크하면 <b>214만 8,200원</b>이 되고, 위젯 숫자도 같이 내려갑니다.",
    "뺀 돈은 원래 결제에서 빼지 않고 <b>“돌려받은 돈”이라는 마이너스 한 줄</b>로 넣었습니다. 그래서 합계, 카테고리, 캘린더, 위젯이 한 번에 맞아요. 체크는 금액과 날짜로 기억해서, 문자로 먼저 들어온 입금이 나중에 뱅크샐러드 기록으로 바뀌어도 풀리지 않습니다. 월급은 아예 목록에 올리지 않고요."])

# 라이브 규칙은 '목업 먼저'에 한 문단으로
main = in_sec(main, "s-flow", "worker/src<br>90개", "worker/src<br>91개")
SAFE = '<div class="fl-safe rise" style="--d:12"><b>라이브를 건드릴 때</b> · 회사 업무 자동화와 같은 서버 → 바뀔 부분부터 확인하고 반영, 비밀값은 출력하지도 채팅에 붙이지도 않는다</div>'
main = in_sec(main, "s-flow", '  <aside class="notes">', f'  {SAFE}\n  <aside class="notes">')
main = set_notes(main, "s-flow", [
    "새 화면은 항상 <b>목업부터</b> 만들었습니다. 폰 폭으로 보는 HTML 목업을 먼저 보고, 제가 '이대로 반영해줘'라고 하면 계산 코드와 테스트를 고치고, 가짜 서버에서 돌려 본 뒤 실제 서버에 반영합니다. 토큰이 없으면 막히는지, 잘못된 값은 거절하는지, 정상 요청은 되는지까지 확인하고요. 그다음 앱으로 옮겨 실제로 빌드해 보고, 커밋은 제 확인을 받고 합니다.",
    "실제 서버 검증은 흔적 없이 합니다. [테스트]라고 적은 문자는 저장이 안 되고, 없는 가게를 고정비에 넣었다가 바로 빼는 식이죠. 서버에 9월 데이터뿐이던 때에는 1년치 가짜 지출 기록으로 로컬 서버를 띄워 지난 달 화면을 미리 봤습니다.",
    "그리고 이 서버에는 <b>회사 업무 자동화도 같이</b> 돌고 있어서 규칙을 정해 두었습니다. 반영 전에 바뀔 부분부터 확인하고, 관리자 키나 비밀번호 같은 비밀값은 출력하지도, 채팅에 붙여 넣지도 않습니다."])

# 끝은 숫자의 길 → 되찾았나 → 감사로
main = in_sec(main, "s-motif", '<div class="kicker rise">처음 장면의 그 숫자</div>', '<div class="kicker rise">이번 달 지출, 한 달 동안</div>')
main = in_sec(main, "s-motif", "<p>처음 장면의 그 숫자로 돌아가 보겠습니다.", "<p>마지막으로, “이번 달 지출”이라는 숫자 하나가 한 달 동안 어떻게 바뀌어 왔는지 보겠습니다.")
main = in_sec(main, "s-motif", "같은 “이번 달 지출”이라는 숫자 하나가 한 달 동안 이렇게 바뀌었습니다.", "")

# 입말로: 발표자 본인이 사용자이고, 개발 용어는 대사에서 풀어 쓴다(화면의 용어는 그대로)
main = in_sec(main, "s-poster", "Claude Code와 열다섯 번의 세션으로 만들었어요.", "Claude Code와 함께 한 달 동안 만들었어요.")
main = in_sec(main, "s-layers", "위는 <b>정합성 층</b>입니다.", "위는 <b>정확함을 맡는 층</b>입니다.")
main = in_sec(main, "s-1500", "요약 JSON 모양도 그대로 둬서", "서버가 앱에 넘기는 요약 형식도 그대로 둬서")
main = in_sec(main, "s-fx", "파서가 '환율이 필요하다'고 돌려주면 n8n이 환율을 받아 다시 부르는 구조라, 파서는 순수 함수로 남습니다.", "문자를 읽는 쪽이 '환율이 필요하다'고 알려 주면, 서버가 그날 환율을 받아 와서 계산합니다.")
main = in_sec(main, "s-import", "요약 GET이 요청마다 원장에서 다시 계산하게 했습니다.", "앱이 요약을 달라고 할 때마다 원장에서 새로 계산하게 했습니다.")
main = in_sec(main, "s-months", "요약 주소에 month를 붙이면 그 달이 끝난 시점으로 같은 계산을 돌려서,", "그 달이 끝난 시점을 기준으로 같은 계산을 다시 돌려서,")
main = in_sec(main, "s-months", "계산량은 1,560건으로 재현해서 18ms였습니다.", "1년치를 다시 계산해도 0.02초 정도였습니다.")
main = in_sec(main, "s-bugs", "입력 경로마다 NFKC 정규화를 넣었습니다.", "들어오는 곳마다 글자 모양을 통일하게 했습니다.")
main = in_sec(main, "s-bugs", "3시간 간격이던 cron,", "3시간 간격이던 자동 실행,")
main = in_sec(main, "s-bugs", "<p>실제 cron은 3시간 간격</p>", "<p>실제 자동 실행은 3시간 간격</p>")
main = in_sec(main, "s-bugs", "<em>→ 입력마다 NFKC 정규화</em>", "<em>→ 입력마다 글자 모양 통일</em>")

# 조용한 버그 첫 사례: 7월 659만원 → 알고 보니 충전을 두 번 센 돈(2번 장의 7월과 이어짐)
x, y = span(main, "s-bugs")
t = main[x:y]
t = re.sub(r'\n    <div class="flip" style="--d:7"><span class="sp">충전</span>.*?</div>', '', t, count=1)
t = t.replace('<div class="bg">', '<div class="bg">\n    <div class="flip" style="--d:1"><span class="sp m">7월 659만</span><p>충전을 지출로 두 번 셈</p><em>→ 내 지갑 충전은 빼기 · 535만</em></div>', 1)
assert "7월 659만" in t and '<span class="sp">충전</span>' not in t
main = main[:x] + t + main[y:]
main = set_notes(main, "s-bugs", [
    "돌아보면 이 프로젝트의 버그는 대부분 <b>에러 없이 틀린 숫자</b>였어요.",
    "제일 큰 게 7월이었습니다. 1년치를 불러왔더니 7월이 <b>659만원</b>으로 나왔어요. 진짜 박살인 줄 알았는데, 발표자료를 만들다가 “600이 넘을 리가 없는데” 싶어서 열어 보니, 통장에서 트래블월렛과 토스페이로 <b>충전한 돈을 지출로 세고</b> 있었습니다. 토스페이는 그 돈으로 산 물건이 따로 잡히니 같은 돈을 두 번 센 거고요. 에러는 하나도 없었습니다. 충전을 빼고 나니 <b>535만원</b>이었어요.",
    "나머지도 비슷합니다. 은행 적요가 전각 문자로 와서 SK텔레콤 고정비가 조용히 안 잡혔고, '쿠팡(와우 멤버십)'이 쇼핑으로 먼저 걸렸고, 가게 이름 대신 결제대행사 이름이 오는 결제도 있었습니다. 9월 1일이 되자 테스트 다섯 개가 한꺼번에 실패하기도 했고, '매시간'이라던 자동 실행은 실제로 3시간 간격이었어요.",
    "그래서 숫자가 이상하면 코드보다 <b>실제 데이터 한 건</b>부터 봅니다."])

# ── 3차 검토 반영(사용자 "전부 반영") ──
# 누적 그래프: 화면 숫자가 충전 제외 전 값이었다(8월 1–27일 누적 3,373,077 − 9월 2,148,200)
main = in_sec(main, "s-curve", '<span data-count="1270242" data-delay="500" data-dur="1700">1,270,242</span>',
              '<span data-count="1224877" data-delay="500" data-dur="1700">1,224,877</span>')
# 두 층 장: 화면도 쉬운 말로, 대사의 '두 원장'도
main = in_sec(main, "s-layers", '<div class="lane rise" style="top:24px;--d:2">정합성 <span>', '<div class="lane rise" style="top:24px;--d:2">정확한 층 <span>')
main = in_sec(main, "s-layers", "두 원장은 요약을 만들 때 합치는데", "두 층의 기록은 요약을 만들 때 합치는데")
# 2막 순서: 빠른 층(문자 → AI → 해외결제)을 끝내고 정확한 층(메일 → 이체는 빼고)으로, 마지막에 둘을 합치는 짝짓기
for sid in ["s-fx"]:
    main, piece = cut(main, sid)
    _, b = span(main, "s-journey")
    main = main[:b] + piece + main[b:]
# 목차 장이 빠졌으니 1막 구분 장에서 네 막을 한 줄로 알린다
main = set_notes(main, "s-act1", ["이야기는 네 막입니다. 1막 CODEF 시절, 9월 24일의 전환점, 2막 새 구조, 3막 앱 기능, 4막 일하는 방식 순서로 갑니다.",
                                  "먼저 1막, 8월 한 달 동안의 이야기예요."])
# 경로 찾기 대사: 마지막 곁가지 문단은 뺀다
x, y = span(main, "s-routes")
t = re.sub(r'\n\s*<p>중간에 두 번 되돌아가기도 했습니다\..*?</p>', '', main[x:y], count=1, flags=re.S)
assert "중간에 두 번" not in t
main = main[:x] + t + main[y:]
# 건수·시간: 충전을 뺀 지금 1,849건, 18ms는 대사처럼 0.02초로
main = in_sec(main, "s-months", '<span data-count="1862" data-delay="500">1,862</span>', '<span data-count="1849" data-delay="500">1,849</span>')
main = in_sec(main, "s-months", "<b>1,862건</b>입니다.", "<b>1,849건</b>입니다.")
main = in_sec(main, "s-months", '<div class="num">18<span class="u">ms</span></div><div class="lab">1,560건 다시 계산</div>',
              '<div class="num">0.02<span class="u">초</span></div><div class="lab">1년치 다시 계산</div>')
main = in_sec(main, "s-motif", "1년치 원장 1,862건", "1년치 원장 1,849건")

# ── 5번 장(결제하고 몇 초 뒤): 실제 내 홈 화면(사용자 캡처 shots/home.jpg) + 처리 순서 줄이 폰에 가리지 않게 ──
x, y = span(main, "s-open")
t = main[x:y]
t = re.sub(r'<div class="hs-status">.*?</div>\n', '', t, count=1, flags=re.S)
t = re.sub(r'\s*<div class="hs-grid">.*?<div class="hs-dock">.*?</div>\n', '\n', t, count=1, flags=re.S)
t = t.replace('<div class="phone home up" style="--w:300px;--d:1">', '<div class="phone up" style="--w:300px;--d:1">', 1)
t = t.replace('<div class="op-delta" id="opDelta">+14,700</div>',
              '<img src="shots/home.jpg" alt="실제 홈 화면: 맨 아래 9월 지출 위젯">\n'
              '        <div class="op-num" id="opWidget"><span class="num" id="opNum">2,143,500</span></div>\n'
              '        <div class="op-delta" id="opDelta">+14,700</div>', 1)
t = t.replace('<span data-p="3">POST /expense-sms</span>', '<span data-p="3">서버</span>', 1)
t = t.replace('<span data-p="4">규칙 파서</span>', '<span data-p="4">문자 읽기</span>', 1)
t = t.replace('<div class="op-note">재현 화면 · 시각과 결제는 예시, 흐름은 실제</div>', '<div class="op-note">실제 내 홈 화면 · 결제와 숫자가 바뀌는 장면은 재현, 흐름은 실제</div>', 1)
t = t.replace('(화면은 재현이고, 시각과 결제는 예시예요. 흐름은 실제와 같습니다.)', '(폰 화면은 실제 제 홈 화면이고, 맨 아래가 지출 위젯이에요. <b>이 큰 위젯은 월세까지 합친 전체 지출</b>이고, 앞에서 본 잠금 화면 숫자는 월세·관리비를 뺀 숫자라 서로 달라요. 결제와 숫자가 바뀌는 장면은 재현이고, 흐름은 실제와 같습니다.)', 1)
assert 'shots/home.jpg' in t and 'hs-grid' not in t and 'hs-status' not in t and 'POST /expense-sms' not in t
main = main[:x] + t + main[y:]
main = main.replace("num.textContent = fmt(1533500);", "num.textContent = fmt(2143500);", 1)
main = main.replace("tween(num, 1533500, 1548200, 900);", "tween(num, 2143500, 2158200, 900);", 1)
assert "1533500" not in main
main = main.replace("</style>", """
/* 5번 장: 캡처 위의 위젯 숫자만 덮어서 바꾼다(위젯 배경 #070707 · 위치는 캡처 기준 %) */
#s-open .op-num{position:absolute;left:10.2%;top:82.6%;width:34%;height:3.5%;z-index:3;background:#070707;display:flex;align-items:center}
#s-open .op-num .num{font:700 calc(var(--w) * .073)/1 -apple-system,"SF Pro Display","Manrope",var(--sans);letter-spacing:-.01em;color:#fff;font-variant-numeric:tabular-nums;transform-origin:0 50%;transition:transform .4s var(--ease)}
#s-open .op-num.bump .num{transform:scale(1.08)}
#s-open .op-delta{left:40%;top:78.8%}
#s-open .op-pipe{max-width:720px;flex-wrap:wrap;row-gap:10px}
</style>""", 1)

# ── 8번 장(첫 라이브): 첫 성공의 기쁨(사용자 "원하던 거 성공 … 이런 거 써줘", 9/28 '개신기방기'는 빼 달라고 함) ──
main = in_sec(main, "s-live", '<div class="kicker rise">2026-08-26 · 첫 라이브</div>', '<div class="kicker rise">2026-08-26 · 첫 성공</div>')
main = in_sec(main, "s-live", '<div class="lab rise" style="--d:5">취소 · 거절 2건 제외</div>',
              '<div class="lab rise" style="--d:5">취소 · 거절 2건 제외</div>\n'
              '    <div class="lv-joy rise" style="--d:9"><b>원하던 게 진짜 됐다!</b><span>카드사 앱이랑 원 단위까지 똑같은 숫자가 떴다</span></div>')
CONF = "".join(f'<i style="--x:{x}px;--y:{y}px;--r:{r}deg;--c:{c};--t:{t}s"></i>' for x, y, r, c, t in [
    (-150, -120, 200, "#2F6DF6", 2.55), (-90, -170, -160, "#FFB020", 2.6), (-20, -190, 240, "#0B4FD1", 2.5), (60, -175, -210, "#34C759", 2.62),
    (130, -130, 180, "#FF5A7A", 2.56), (170, -60, -140, "#A9C4FF", 2.66), (-175, -40, 150, "#34C759", 2.58), (100, -200, 260, "#FFB020", 2.52),
    (-120, -210, -230, "#FF5A7A", 2.64), (20, -140, 190, "#A9C4FF", 2.6)])
main = in_sec(main, "s-live", '        <i class="rc-edge"></i>\n      </div>\n    </div>\n  </div>',
              '        <i class="rc-edge"></i>\n      </div>\n    </div>\n'
              f'    <div class="lv-conf" aria-hidden="true">{CONF}</div>\n'
              '    <div class="stamp lv-stamp" style="--sd:2.5s">첫 성공!</div>\n  </div>')
main = set_notes(main, "s-live", [
    "그렇게 8월 26일, 처음으로 실제 카드 내역이 들어왔습니다. 현대카드 한 장으로, 원본 67건에서 취소와 거절 2건을 빼고 65건, <b>166만 993원</b>.",
    "카드사 앱에 뜨는 금액과 <b>원 단위까지 똑같은 걸</b> 확인했을 때, 이 프로젝트에서 처음으로 “됐다” 싶었습니다. 원하던 게 진짜 된다는 게 솔직히 <b>신기했어요.</b>"])
main = main.replace("</style>", """
/* 8번 장: 첫 성공 — 영수증에 도장 + 색종이 */
#s-live .lv-joy{margin-top:14px;display:flex;flex-direction:column;gap:8px;padding:16px 20px;border-radius:16px;background:var(--blue-soft);border-left:4px solid var(--blue)}
#s-live .lv-joy b{font:700 26px/1.2 var(--sans);letter-spacing:-.03em;color:var(--blue)}
#s-live .lv-joy span{font:500 16px/1.4 var(--sans);color:var(--ink-2)}
#s-live .lv-stamp{right:-18px;bottom:40px;font-size:30px}
#s-live .lv-conf{position:absolute;left:50%;bottom:120px;width:0;height:0;pointer-events:none;z-index:3}
#s-live .lv-conf i{position:absolute;left:0;top:0;width:9px;height:14px;border-radius:2px;background:var(--c);opacity:0}
.slide.on#s-live .lv-conf i{animation:lvConf 1.6s cubic-bezier(.2,.7,.3,1) both;animation-delay:var(--t)}
@keyframes lvConf{0%{opacity:1;transform:translate(0,0) rotate(0) scale(.6)}70%{opacity:1}100%{opacity:0;transform:translate(var(--x),var(--y)) rotate(var(--r)) scale(1)}}
</style>""", 1)

# ── 두 층을 합치는 규칙을 시간 순서로(사용자 문구 "가장 빠른 정보를 문자로 받고, 나중에 뱅크샐러드로 정확하게 맞추기") ──
main = in_sec(main, "s-layers", '<span class="pill blue lg">내보내기 기간 안은 뱅크샐러드가 정답 · 나머지만 문자로</span>',
              '<span class="pill blue lg">가장 빠른 정보는 문자로 받고, 나중에 뱅크샐러드로 정확하게 맞추기</span>')
main = in_sec(main, "s-layers", "두 층의 기록은 요약을 만들 때 합치는데, 규칙은 하나입니다. 내보내기 기간 안은 뱅크샐러드가 정답이고, 그 뒤와 아직 동기화 안 된 결제만 문자로 메웁니다.",
              "두 층은 이렇게 합칩니다. <b>가장 빠른 정보는 문자로 먼저 받고, 나중에 뱅크샐러드로 정확하게 맞춥니다.</b> 뱅크샐러드를 불러오면 그 기간은 뱅크샐러드 기록으로 바뀌고, 아직 안 올라온 최근 결제만 문자로 남아요.")
main = in_sec(main, "s-act3", '<div class="q">정답은 하나(뱅크샐러드), 빈틈만 문자로</div>', '<div class="q">빠른 건 문자로, 정확한 건 뱅크샐러드로</div>')
main = in_sec(main, "s-act3", "2막에서 얻은 건 <b>정답은 하나, 빈틈만 문자로</b>입니다. 뱅크샐러드가 정답이고, 문자는 아직 안 올라온 결제만 메웁니다.",
              "2막에서 얻은 건 <b>빠른 건 문자로, 정확한 건 뱅크샐러드로</b>입니다. 문자로 먼저 알고, 뱅크샐러드로 나중에 맞춥니다.")

# ── 16번 장(이체는 빼고 지출만): 템포를 두 배쯤 느리게(사용자 "내용은 좋은데 너무 빠르다") ──
# 왼쪽 그림(계좌 → 페이 → 가게)을 먼저 보여 주고, 약 2초 뒤 오른쪽 숫자(144행 → 100건 → 합계)가 차례로
main = in_sec(main, "s-xfer", '<span data-count="144" data-delay="300">', '<span data-count="144" data-delay="2700">')
main = in_sec(main, "s-xfer", '<span data-count="100" data-delay="700">', '<span data-count="100" data-delay="3200">')
main = in_sec(main, "s-xfer", 'data-count="2168586" data-delay="1000" data-dur="1600"', 'data-count="2168586" data-delay="3600" data-dur="1900"')
main = in_sec(main, "s-xfer", '<span class="pill solid rise" style="--d:12">', '<span class="pill solid rise" style="--d:18">')
# 실제 사례(사용자 "실제 사례를 좀 끼면 좋겠어"): 7/4 09:12 통장→토스페이 충전 50,000 + 같은 순간 토스로 배민 36,340
EX = ('<div class="xf-ex rise" style="--d:9"><span class="lab">실제 사례 · 7월 4일 오전 9:12</span>'
      '<div class="row no"><span>통장 → 토스페이 충전</span><b>50,000원</b><em>안 셈 · 내 돈을 옮긴 것</em></div>'
      '<div class="row yes"><span>토스페이 → 배민</span><b>36,340원</b><em>셈 · 실제로 쓴 돈</em></div>'
      '<p>둘 다 세면 <b>86,340원</b> — 같은 돈이 두 번 잡힌다</p></div>')
main = in_sec(main, "s-xfer", '  <div class="xn">', f'  {EX}\n  <div class="xn">')
x, y = span(main, "s-xfer")
t = main[x:y]
t = t.replace("그래서 이체까지 세면 같은 돈을 두 번 세게 됩니다. 지출만 합산하기로 했습니다.</p>",
              "그래서 이체까지 세면 같은 돈을 두 번 세게 됩니다. 지출만 합산하기로 했습니다.</p>\n    <p>실제로 7월 4일 아침 9시 12분에, 통장에서 토스페이로 <b>5만원을 충전</b>하고 같은 순간 토스로 <b>배달 36,340원</b>을 결제했어요. 제가 실제로 쓴 돈은 36,340원인데, 충전까지 세면 86,340원이 됩니다.</p>", 1)
assert "7월 4일 아침" in t
main = main[:x] + t + main[y:]
main = main.replace("</style>", """
#s-xfer .xf-ex{position:absolute;left:72px;top:500px;width:600px;padding:16px 20px;border-radius:18px;background:var(--paper);border:1px solid var(--line);display:flex;flex-direction:column;gap:8px}
#s-xfer .xf-ex .lab{font:600 12px/1 var(--mono);letter-spacing:.08em;color:var(--blue);margin-bottom:2px}
#s-xfer .xf-ex .row{display:grid;grid-template-columns:1fr auto 170px;align-items:baseline;gap:14px;font:500 16px/1.3 var(--sans)}
#s-xfer .xf-ex .row b{font:800 20px/1 var(--display);font-variant-numeric:tabular-nums}
#s-xfer .xf-ex .row em{font-style:normal;font:600 13px/1.3 var(--sans);text-align:right}
#s-xfer .xf-ex .row.no{color:var(--ink-3)}
#s-xfer .xf-ex .row.no b{color:var(--ink-4);text-decoration:line-through}
#s-xfer .xf-ex .row.yes b,#s-xfer .xf-ex .row.yes em{color:var(--blue)}
#s-xfer .xf-ex p{margin:4px 0 0;font:500 14px/1.4 var(--sans);color:var(--ink-2)}
.slide.on#s-xfer .xf-ex{animation-duration:1.1s;animation-delay:2.2s}
#s-xfer .xf .al.no b{--sd:2.6s !important}
.slide.on#s-xfer .xf .rise,.slide.on#s-xfer .xf .pop{animation-duration:1.1s;animation-delay:calc(var(--d,0) * 200ms + 200ms)}
.slide.on#s-xfer .xf .draw{animation-duration:2s;animation-delay:calc(var(--d,0) * 200ms + 400ms)}
.slide.on#s-xfer .xn .rise{animation-duration:1.1s;animation-delay:calc(var(--d,0) * 200ms + 2000ms)}
</style>""", 1)

# ── 22번 장(고정비): 내가 고정비를 추가하고 뺄 수 있다는 점(사용자 요청) ──
# 앱 「지출 내역에서 고르기」로 추가, 직접 추가한 건 「고정비에서 빼기」로 뺀다(기본 8개는 코드 목록이라 앱에서 못 뺌)
main = in_sec(main, "s-fixed", '<span class="pill blue rise" style="--d:10">지출 내역에서 골라 추가 → 매달 반복</span>',
              '<span class="pill blue rise" style="--d:10">내가 직접 고르기 · 지출 내역에서 추가, 필요 없으면 다시 빼기 → 매달 반복</span>')
main = in_sec(main, "s-fixed", "<p>그리고 지출 내역에서 결제를 체크하면 그 가게가 매달 고정비가 되게 했습니다.",
              "<p>그리고 고정비는 <b>제가 직접 고칠 수 있게</b> 했습니다. 앱의 지출 내역에서 결제를 체크하면 그 가게가 매달 고정비가 되고, 필요 없어지면 「고정비에서 빼기」로 다시 뺍니다.")

# ── 26번 장(월별 지출 1년치): 기록이 어디에, 왜 거기 쌓이는지 한 줄(사용자 요청) ──
STORE = ('<div class="m-store rise" style="--d:10">'
         '<div><b>어디에</b>n8n 안의 저장 칸 — 따로 DB를 만들지 않았다</div>'
         '<div><b>왜</b>1년치 1,849건도 작아서 충분하고, 추가 비용·관리 없이 바로 쓸 수 있어서</div></div>')
main = in_sec(main, "s-months", '  <div class="ph-cap">', f'  {STORE}\n  <div class="ph-cap">')
main = in_sec(main, "s-months", "1년치를 다시 계산해도 0.02초 정도였습니다.",
              "1년치를 다시 계산해도 0.02초 정도였습니다. 이 기록은 따로 DB를 만들지 않고 <b>n8n 안의 저장 칸</b>에 쌓아 둡니다. 1,849건이면 작아서 충분하고, 추가 비용이나 관리할 게 없어서요.")
main = main.replace("</style>", """
/* 26번 장: 막대를 조금 줄이고, 숫자 줄 아래에 '어디에 · 왜' 두 줄 */
#s-months .bars{height:250px !important}
#s-months .m-stats{bottom:128px !important}
#s-months .m-store{position:absolute;left:72px;width:680px;top:614px;padding:12px 18px;border-radius:14px;background:var(--blue-soft);display:flex;flex-direction:column;gap:6px;font:500 15px/1.4 var(--sans);color:var(--ink)}
#s-months .m-store b{display:inline-block;min-width:54px;font:600 12px/1 var(--mono);letter-spacing:.08em;color:var(--blue)}
</style>""", 1)

# ── 4막 첫 장: 만들면서 필요했던 것(타임라인 대신, 사용자 "세션은 별로 안 궁금할 듯, 준비사항이 있으면 좋겠다") ──
# 처음 제목은 '만들기 전에 준비한 것'이었는데, 문자 알림·Gmail은 9/24에 준비한 거라 9/28 검토 때 '만들면서 필요했던 것'으로
# 사실 확인: 애플 개발자 2026-08-28 가입 연 $99(HANDOFF), 문자 알림 9/24 신청 월 300+300+900원, Gmail은 gmail.readonly만,
# n8n은 원래 쓰던 Railway 인스턴스(업무 자동화와 같은 서버). 서버비는 Railway Hobby 기본 요금 월 $5(공식 요금표, 2026-09-28 확인) —
# 카드 결제는 부가세 포함 약 7,600원(5월 실제 7,606원). 9월 30,180원은 사용자가 업무 자동화를 늘려서(사용자)
PREP = [
    ("서버", "Railway의 n8n", "회사 업무 자동화용으로 원래 쓰던 서버에 얹음", "월 $5 · 기본 요금"),
    ("앱 설치", "애플 개발자 등록", "내 아이폰에 앱·위젯을 깔려고 · 8/28 가입", "연 $99"),
    ("메일 읽기", "구글 클라우드 · Gmail", "뱅크샐러드 메일을 서버가 읽게 · 읽기 권한만", "무료"),
    ("문자", "결제 문자 알림 신청", "현대카드 · KB국민카드 · 국민은행", "월 1,500원"),
    ("자동화", "아이폰 단축어", "결제 문자가 오면 서버로 보내기", "무료"),
    ("정확한 기록", "뱅크샐러드", "카드·계좌 연결, 엑셀 내보내기 암호 설정", "무료"),
    ("AI", "OpenAI API 키", "규칙이 못 읽은 문자만 읽히기", "쓴 만큼 · 드물게"),
    ("개발", "맥 + Xcode", "Windows에서 시작해 맥으로 · 앱 빌드", "갖고 있던 것"),
]
cards = "".join(f'<div class="pp-c rise" style="--d:{i + 2}"><span class="t">{t}</span><b>{b}</b><p>{p}</p><span class="cost{" free" if c in ("무료", "갖고 있던 것") else ""}">{c}</span></div>'
                for i, (t, b, p, c) in enumerate(PREP))
S_PREP = f'''<section class="slide" id="s-prep" data-title="만들면서 필요했던 것" data-act="4막 · 일하는 방식">
  <header class="hd"><div class="kicker rise">코드 말고도</div><h2 class="h2 rise" style="--d:1">만들면서 <span class="blue">필요했던 것</span></h2></header>
  <div class="pp">{cards}</div>
  <div class="pp-sum rise" style="--d:11"><b>드는 돈</b>서버 기본 요금 월 $5(약 7,600원) + 문자 알림 월 1,500원 + 애플 개발자 연 $99 — AI는 쓴 만큼(드물게), 나머지는 무료</div>
  <aside class="notes">
    <p>일하는 방식 얘기 전에, 만들면서 필요했던 것들입니다. 해 보니 <b>코딩 말고도 챙길 게 많았어요.</b></p>
    <p>서버는 회사 업무 자동화용으로 원래 쓰던 Railway의 n8n에 얹었고, 제 아이폰에 앱과 위젯을 깔려고 애플 개발자 등록을 했습니다. 1년에 99달러예요. 뱅크샐러드 메일을 서버가 읽게 하려고 구글 클라우드에서 Gmail 읽기 권한을 받았고, 카드사와 은행 세 곳에 결제 문자 알림을 신청했습니다. 문자가 오면 서버로 보내는 건 아이폰 단축어로 했고요.</p>
    <p>정리하면 드는 돈은 <b>서버 기본 요금 월 5달러, 문자 알림 월 1,500원, 애플 개발자 연 99달러</b>입니다. 서버 기본 요금은 카드로 7,600원쯤이고, 원래 업무 자동화용으로 내던 돈이라 이 프로젝트 때문에 늘어난 건 거의 없어요. AI는 규칙이 못 읽은 문자에만 써서 쓴 만큼 조금 나오고, 나머지는 무료입니다.</p>
  </aside>
</section>
'''
_, b = span(main, "s-act4")
main = main[:b] + S_PREP + main[b:]
main = in_sec(main, "s-act4", '<p class="dv-sub rise" style="--d:2">목업 먼저 · 라이브는 조심 · 배운 것</p>', '<p class="dv-sub rise" style="--d:2">필요했던 것 · 목업 먼저 · 조용한 버그</p>')
main = main.replace("</style>", """
/* 4막 첫 장: 만들기 전에 준비한 것 */
#s-prep .pp{position:absolute;left:72px;right:72px;top:228px;display:grid;grid-template-columns:repeat(4,1fr);gap:14px}
#s-prep .pp-c{position:relative;display:flex;flex-direction:column;gap:6px;padding:16px 18px 44px;min-height:156px;border-radius:16px;border:1px solid var(--line-2);background:#fff}
#s-prep .pp-c .t{font:600 11.5px/1 var(--mono);letter-spacing:.08em;color:var(--blue)}
#s-prep .pp-c b{font:700 19px/1.3 var(--sans);letter-spacing:-.02em;color:var(--ink)}
#s-prep .pp-c p{margin:0;font:400 14px/1.45 var(--sans);color:var(--ink-2)}
#s-prep .pp-c .cost{position:absolute;left:18px;bottom:14px;font:700 14px/1 var(--sans);color:var(--blue)}
#s-prep .pp-c .cost.free{color:var(--ink-3);font-weight:500}
#s-prep .pp-sum{position:absolute;left:72px;right:72px;top:586px;display:flex;align-items:baseline;gap:16px;padding:14px 20px;border-radius:14px;background:var(--blue-soft);font:600 17px/1.4 var(--sans);color:var(--ink)}
#s-prep .pp-sum b{flex:none;font:600 12px/1 var(--mono);letter-spacing:.1em;color:var(--blue)}
</style>""", 1)
# ── 새 장(2026-09-28 사용자 요청 "카테고리별로 실제 돈을 어디에 많이 썼는지"): 26번 '월별 지출 1년치' 바로 뒤 ──
# 1년치를 불러왔다는 얘기 다음에 "그래서 어디에 썼나"가 오도록. (2번 뒤는 '그달이 끝나고서야 봤다 → 왜 만들었나' 연결이 끊겨서 피함)
# 숫자: 라이브 요약 GET ?month=2026-01…09의 byCategory(읽기만). 9월은 transactions 중 9/27까지 — 9/27 20:05 문자 1건(간편결제 1만원)은
# 발표자료의 다른 숫자(9월 27일 오후 기준, 9월 2,148,200)에 맞춰 뺐다. 합계 33,307,336 = 2번 장 YEAR_SUM.
# 3·5·7월 줄은 그 달 byCategory에서: 3월 쇼핑 2,143,871·생활 1,602,509 / 5월 의료/건강 1,178,810 / 7월 쇼핑 1,196,988·여행/숙박 1,121,490.
# 쇼핑이 그 달 1위였던 달: 1·2·3·4·6·7·8월(5월은 의료/건강, 9월은 주거/공과금). 카페 220번 ÷ 270일(1/1–9/27) ≈ 5일에 4번.
WHERE_TOTAL = 33307336
WHERE = [("쇼핑", 8781773), ("의료/건강", 2948480), ("주거/공과금", 2891181), ("생활", 2516863),
         ("식비", 2491885), ("구독/디지털", 1820520), ("카페", 1488546), ("여행/숙박", 1168490)]
WHERE_SPIKE = {"쇼핑", "생활", "의료/건강", "여행/숙박"}  # → 단계에서 '박살 난 달의 이유'와 같이 파랗게
WHERE_REST_N = 19  # 나머지 카테고리 수(돌려받은 돈 −125,000 줄은 빼고 셈)


def _man(v):
    return f"{v / 10000:.0f}만"


_top = WHERE[0][1]
_rows = "".join(
    f'<div class="wr rise{" hot" if i == 0 else ""}{" sp" if n in WHERE_SPIKE else ""}" style="--d:{i + 2}">'
    f'<span class="n">{i + 1}</span><b>{n}</b><span class="tr"><i style="--w:{a / _top * 100:.1f}%;--i:{i}"></i></span>'
    f'<span class="a">{_man(a)}</span><span class="p">{a / WHERE_TOTAL * 100:.1f}%</span></div>'
    for i, (n, a) in enumerate(WHERE))
_rest = WHERE_TOTAL - sum(a for _, a in WHERE)
_rows += (f'<div class="wr rest rise" style="--d:10"><span class="n"></span><b>그 밖 {WHERE_REST_N}개</b>'
          f'<span class="tr"><em>돌려받은 돈 −12.5만 포함</em></span><span class="a">{_man(_rest)}</span>'
          f'<span class="p">{_rest / WHERE_TOTAL * 100:.1f}%</span></div>')
S_WHERE = f'''<section class="slide" id="s-where" data-title="어디에 제일 많이 썼나" data-act="3막 · 앱" data-steps="1">
  <header class="hd"><div class="kicker rise">2026년 1월 1일 – 9월 27일 · 카테고리별</div><h2 class="h2 rise" style="--d:1">어디에 <span class="blue">제일 많이</span> 썼나</h2></header>
  <div class="wl">{_rows}</div>
  <div class="wh-r" data-step-out="1">
    <div class="rise" style="--d:6"><div class="num"><span data-count="26.4" data-dec="1" data-delay="700">26.4</span><span class="u">%</span></div><div class="lab">쇼핑 · 430번 · 8,781,773원<br>쓴 돈 4원 중 1원꼴</div></div>
    <div class="rise" style="--d:8"><div class="num"><span data-count="220" data-delay="1000">220</span><span class="u">번</span></div><div class="lab">카페 · 1,488,546원<br>5일에 4번꼴</div></div>
  </div>
  <div class="wh-r why" data-step="1">
    <span class="kicker">박살 난 달의 이유</span>
    <div class="mo"><b>3월 520만</b><span>쇼핑 214만 + 생활 160만</span></div>
    <div class="mo"><b>5월 407만</b><span>의료/건강 118만</span></div>
    <div class="mo"><b>7월 535만</b><span>쇼핑 120만 + 여행/숙박 112만</span></div>
  </div>
  <aside class="notes">
    <p>1년치가 들어오니까 월별 합계만이 아니라 <b>제 돈이 어디로 갔는지</b>도 보였습니다. 올해 1월 1일부터 9월 27일까지를 카테고리별로 모아 봤어요. 앞에서 본 올해 합계 3,331만원이 이렇게 나뉩니다.</p>
    <p>1위는 압도적으로 <b>쇼핑</b>입니다. 878만원, 430번. 쓴 돈 4원 중 1원꼴이 쇼핑이었어요. 2위부터는 의료·건강, 주거·공과금, 생활, 식비가 250만원에서 300만원 정도로 비슷합니다.</p>
    <p>그리고 카페. 금액은 7위인데 <b>횟수가 220번</b>이에요. 5일에 4번꼴로 갔더라고요.</p>
    <p>(→) 앞에서 본 박살 난 달들도 여기서 이유가 보입니다. 3월은 쇼핑 214만원에 생활 160만원, 5월은 의료·건강 118만원, 7월은 쇼핑 120만원에 여행·숙박 112만원이었어요. 쇼핑은 아홉 달 중 일곱 달이 1위라서, 줄인다면 여기부터입니다.</p>
  </aside>
</section>
'''
_, b = span(main, "s-months")
main = main[:b] + S_WHERE + main[b:]
main = main.replace("</style>", """
/* 새 장: 어디에 제일 많이 썼나(카테고리별, 올해) */
#s-where .wl{position:absolute;left:72px;top:212px;width:770px;display:flex;flex-direction:column;gap:6px}
#s-where .wr{display:grid;grid-template-columns:28px 118px 1fr 70px 58px;align-items:center;column-gap:14px;height:40px}
#s-where .wr .n{font:700 14px/1 var(--display);color:var(--ink-3);text-align:center}
#s-where .wr b{font:600 17px/1 var(--sans);letter-spacing:-.02em;color:var(--ink);transition:color .4s}
#s-where .wr .tr{position:relative;height:14px;border-radius:7px;background:var(--paper)}
#s-where .wr .tr i{position:absolute;left:0;top:0;bottom:0;width:var(--w);border-radius:7px;background:#C8D2E4;transform-origin:left;transition:background .4s}
.slide.on#s-where .wr .tr i{animation:wipe .9s var(--ease) both;animation-delay:calc(var(--i) * 90ms + 450ms)}
#s-where .wr .a{font:700 18px/1 var(--display);letter-spacing:-.02em;text-align:right;color:var(--ink);font-variant-numeric:tabular-nums}
#s-where .wr .p{font:500 14px/1 var(--mono);text-align:right;color:var(--ink-3)}
#s-where .wr.hot{height:48px}
#s-where .wr.hot .tr{height:20px;border-radius:10px}
#s-where .wr.hot .tr i{background:var(--ink);border-radius:10px}
#s-where .wr.hot b,#s-where .wr.hot .a{font-size:21px}
#s-where .wr.rest{height:46px;margin-top:6px;padding-top:6px;border-top:1px dashed var(--line-2)}
#s-where .wr.rest b{font-weight:500;color:var(--ink-2)}
#s-where .wr.rest .tr{background:none;height:auto;font:500 13px/1 var(--sans);color:var(--ink-3)}
#s-where .wr.rest em{font-style:normal}
#s-where .wr.rest .a{color:var(--ink-2)}
.slide[data-cur="1"]#s-where .wr.sp b{color:var(--blue)}
.slide[data-cur="1"]#s-where .wr.sp .tr i{background:var(--blue)}
#s-where .wh-r{position:absolute;left:890px;right:72px;top:220px;display:flex;flex-direction:column;gap:34px}
#s-where .wh-r .num{font-size:64px}
#s-where .wh-r .lab{margin-top:10px;line-height:1.55}
#s-where .why{gap:14px}
#s-where .why .mo{display:flex;flex-direction:column;gap:8px;padding:14px 18px;border-radius:14px;background:var(--blue-soft);border-left:4px solid var(--blue)}
#s-where .why .mo b{font:700 20px/1.1 var(--sans);letter-spacing:-.02em;color:var(--ink)}
#s-where .why .mo span{font:500 16px/1.35 var(--sans);color:var(--ink-2)}
</style>""", 1)

# 세션 수는 청중이 궁금해하지 않는다(사용자) — 표지 칩과 부록 Q5에서도 뺀다
main = in_sec(main, "s-poster", "Claude Code · 15세션", "Claude Code")

# 해외결제 장 대사: 9월 서버비가 오른 건 업무 자동화를 늘려서(사용자) — 이 프로젝트 비용처럼 들리지 않게
main = in_sec(main, "s-fx", "공교롭게도 이 첫 문자가 이 프로젝트의 서버비, <b>Railway</b>였습니다. 8월에 9,274원이던 게 9월엔 22.12달러였어요.",
              "공교롭게도 이 첫 문자가 이 프로젝트가 돌아가는 서버의 요금, <b>Railway</b>였습니다. 9월엔 제가 회사 업무 자동화를 여러 개 더 올려서 22.12달러가 나왔어요.")

# 4막 구분 장 대사: '배운 것' 장을 뺐으니
main = in_sec(main, "s-act4", "마지막 4막, 일하는 방식과 배운 것입니다.", "마지막 4막, 일하는 방식입니다.")

# 마지막 장 대사: 부록(질문 목록)을 뺐으니 안내도 뺀다
main = in_sec(main, "s-end", "\n    <p>(→ 한 번 더 넘기면 자주 받을 질문 목록. 줄을 누르면 그 답으로 바로 갑니다.)</p>", "")

# ── 29번 장(목업 먼저): 단계마다 누가 했는지 나/Claude 표시(사용자 요청) ──
ME, CL = '<i class="me">나</i>', '<i class="cl">Claude</i>'
WHO = {  # 단계 제목 → (표시, 설명)
    "목업": (f"{CL}<span>→</span>{ME}", "만들고 → 봄"),
    "확인": (ME, "결정"),
    "로직 + 테스트": (CL, "코드 · 테스트"),
    "라이브": (CL, "반영 · 확인"),
    "앱": (f"{CL}<span>→</span>{ME}", "빌드 → 폰 설치"),
    "커밋": (f"{ME}<span>→</span>{CL}", "확인 → 저장"),
}
x, y = span(main, "s-flow")
t = main[x:y]
for title, (tag, cap) in WHO.items():
    m = re.search(r'(<b>' + re.escape(title) + r'</b><small>.*?</small>)</div>', t)
    assert m, title
    t = t[:m.end(1)] + f'<div class="who">{tag}</div><span class="who-c">{cap}</span>' + t[m.end(1):]
t = t.replace("비밀값은 출력하지도, 채팅에 붙여 넣지도 않습니다.</p>",
              "비밀값은 출력하지도, 채팅에 붙여 넣지도 않습니다.</p>\n    <p>단계마다 누가 했는지 표시해 뒀는데, <b>저는 보고 정하는 일</b>을 했고, 만들고 검사하고 올리는 건 <b>Claude</b>가 했습니다. 폰에 설치하는 것과 저장 전 확인은 제가 하고요.</p>", 1)
assert "단계마다 누가 했는지" in t
main = main[:x] + t + main[y:]
main = main.replace("</style>", """
/* 29번 장: 나 / Claude 표시 */
#s-flow .who{display:flex;align-items:center;gap:5px;margin-top:4px}
#s-flow .who i{font:700 13px/1 var(--sans);font-style:normal;padding:6px 10px;border-radius:999px}
#s-flow .who i.me{background:var(--blue);color:#fff}
#s-flow .who i.cl{background:#fff;color:var(--ink);border:1.5px solid var(--ink-4)}
#s-flow .who span{font:600 12px/1 var(--sans);color:var(--ink-4)}
#s-flow .who-c{font:500 12.5px/1.2 var(--sans);color:var(--ink-3);margin-top:-4px}
</style>""", 1)

# ── 29번 장: 아래 네 줄(테스트 문자·로컬 서버·엑셀 162행·라이브 규칙) 빼기(사용자 "필요 없을 듯") ──
x, y = span(main, "s-flow")
t = main[x:y]
t, n1 = re.subn(r'\s*<div class="fl-b">.*?</div>', '', t, count=1, flags=re.S)
t, n2 = re.subn(r'\s*<div class="fl-safe[^"]*"[^>]*>.*?</div>', '', t, count=1, flags=re.S)
assert n1 == 1 and n2 == 1, (n1, n2)
main = main[:x] + t + main[y:]
main = set_notes(main, "s-flow", [
    "새 화면은 항상 <b>목업부터</b> 만들었습니다. 폰 폭으로 보는 HTML 목업을 먼저 보고, 제가 '이대로 반영해줘'라고 하면 계산 코드와 테스트를 고치고, 가짜 서버에서 돌려 본 뒤 실제 서버에 반영합니다. 열쇠(토큰) 없이 부르면 막히는지, 잘못된 값은 거절하는지, 정상 요청은 통과하는지까지 확인하고요. 그다음 앱으로 옮겨 실제로 빌드해 보는데, 폰에 까는 건 고칠 때마다 하지 않고 <b>여러 건을 모아서 한 번에</b> 합니다. 커밋은 제 확인을 받고 하고요.",
    "단계마다 누가 했는지 표시해 뒀는데, <b>저는 보고 정하는 일</b>을 했고, 만들고 검사하고 올리는 건 <b>Claude</b>가 했습니다. 폰에 설치하는 것과 저장 전 확인은 제가 하고요."])
main = main.replace("</style>", """
#s-flow .fl{top:320px !important}
</style>""", 1)

# ── 30번 장(조용한 버그): 한 장 안에서 → 누를 때마다 버그 하나씩, 오른쪽에 실제 사례(사용자 "각 실제 사례도 한 페이지에서") ──
# 사례 출처: 7월 충전 3건(라이브 7월 내역) · SK텔레콤(HISTORY 9/15, 국민은행 적요 전각 'ＳＫ') · 쿠팡 와우 7,890원(7/31) ·
# NHNKCP(7/4 네이버페이 3건) · 9/1 테스트 5개(HANDOFF §7) · '스케줄 (매시간)' 실제 cron 0 6,9,12,15,18,21(HANDOFF §7)
# 9/28 검토(사용자 "전부 다 고쳐줘"): 5번(9/1 테스트)은 앱이 아니라 검사가 틀린 이야기, 6번('매시간')은 버그가 아니고
# 25번 장(정기 확인)과 시간표까지 겹쳐서 앞의 넷만 보여 준다 — 넷 다 '에러 없이 틀린 숫자'. 되살리려면 SHOW = 6
SHOW = 4
N_KO = {4: "넷", 5: "다섯", 6: "여섯"}[SHOW]
BUG_LIST = [("7월 659만", "충전을 두 번 셈"), ("ＳＫ텔레콤", "글자 모양이 달랐다"), ("쿠팡(와우 멤버십)", "규칙 순서"),
            ("NHNKCP", "결제대행사 이름"), ("9/1", "날짜에 묶인 테스트"), ("“매시간”", "이름과 실제가 달랐다")]
BUG_PANELS = [
    ('실제 사례 · 2026년 7월', '충전을 지출로 두 번 셌다',
     '<div class="ex-rows"><div><span>7/4 09:12</span><em>통장 → 토스페이 충전</em><b>50,000</b></div>'
     '<div><span>7/11 17:21</span><em>통장 → 트래블월렛</em><b>278,934</b></div>'
     '<div><span>7/14 14:45</span><em>통장 → 트래블월렛</em><b>918,840</b></div></div>'
     '<div class="ex-res"><s>6,596,721원</s><i>→</i><b>5,348,947원</b><small>충전 3건 1,247,774원 빼기</small></div>',
     '통장에서 내 지갑으로 옮긴 충전은 ‘지출’로 와도 뺀다'),
    ('실제 사례 · 9월 15일', '통신비가 나갔는데 “안 나감”으로 보였다',
     '<p class="ex-q">“오늘 SK텔레콤 23,100원 빠져나갔는데 고정비에 변동이 없다”</p>'
     '<div class="ex-vs"><div><small>통장에 찍힌 글자</small><b>ＳＫ텔레콤</b></div><i>≠</i><div><small>고정비 규칙</small><b>SK텔레콤</b></div></div>'
     '<p class="ex-n">눈에는 같지만 폭이 넓은 글자(전각)라 컴퓨터에겐 다른 글자</p>',
     '들어오는 글자를 표준 모양으로 바꾼 뒤 비교'),
    ('실제 사례 · 매달 7,890원', '멤버십이 쇼핑으로 잡혔다',
     '<div class="ex-rows"><div><span>7/31</span><em>쿠팡(와우 멤버십)</em><b>7,890</b></div></div>'
     '<ol class="ex-rule"><li class="no"><b>‘쿠팡’</b> → 쇼핑<em>먼저 걸림</em></li><li class="yes"><b>‘와우 멤버십’</b> → 구독 · 고정비<em>이제 먼저 봄</em></li></ol>'
     '<p class="ex-n">규칙은 위에서부터 처음 맞는 걸 쓴다 · 컬리 멤버십도 같은 이유</p>',
     '예외를 먼저 보는 우선 규칙'),
    ('실제 사례 · 7월 4일', '가게 이름 대신 결제대행사 이름',
     '<div class="ex-rows"><div><span>07:50</span><em>NHNKCP · 네이버페이</em><b>4,000</b></div>'
     '<div><span>08:32</span><em>NHNKCP · 네이버페이</em><b>500</b></div>'
     '<div><span>08:34</span><em>NHNKCP · 네이버페이</em><b>4,000</b></div></div>'
     '<p class="ex-n">NHNKCP·토스페이먼츠 같은 결제대행사 이름만 와서, 뭘 샀는지 알 수 없다</p>',
     '대행사 이름을 떼고 분류, 모르면 ‘기타’'),
    ('실제 사례 · 9월 1일', '코드는 그대로인데 테스트 5개가 한꺼번에 실패',
     '<div class="ex-vs"><div><small>8월 31일</small><b>전부 통과</b></div><i>→</i><div><small>9월 1일</small><b class="bad">5개 실패</b></div></div>'
     '<p class="ex-n">8월 데이터로 만든 테스트가 ‘이번 달’을 오늘 날짜로 골랐다 — 9월이 되자 8월 데이터가 지난달이 됐다</p>',
     '테스트에 기준 날짜를 직접 넣기 · 시계를 연말·연초로 돌려도 통과'),
    ('실제 사례 · 9월 2일', '“연동이 안 되는 것 같다”',
     '<div class="ex-vs"><div><small>이름</small><b>스케줄 (매시간)</b></div><i>≠</i><div><small>실제 설정</small><b>6·9·12·15·18·21시</b></div></div>'
     '<p class="ex-n">하루 6번, 밤엔 9시간 공백 — 방금 쓴 돈이 최대 3시간 안 보였다</p>',
     '버그는 아니었다 · 이름을 실제대로 고치고 문서에 적음 (지금은 버튼 방식)'),
]
rows = "".join(f'<button type="button" class="bl-r" data-b="{i}"><span class="n">{i + 1}</span><b>{a}</b><small>{b}</small></button>'
               for i, (a, b) in enumerate(BUG_LIST[:SHOW]))
panels = "".join(f'<div class="bx" data-b="{i}"><span class="bx-tag">{tag}</span><b class="bx-t">{title}</b>{body}<p class="bx-fix">→ {fix}</p></div>'
                 for i, (tag, title, body, fix) in enumerate(BUG_PANELS[:SHOW]))
x, y = span(main, "s-bugs")
t = main[x:y]
t = t.replace('<section class="slide" id="s-bugs" data-title="에러 없는 버그 여섯" data-act="4막 · 일하는 방식">',
              f'<section class="slide" id="s-bugs" data-title="에러 없는 버그 {N_KO}" data-act="4막 · 일하는 방식" data-steps="{SHOW - 1}">', 1)
t = t.replace('조용한 버그 <span class="blue">여섯</span>', f'조용한 버그 <span class="blue">{N_KO}</span>', 1)
t, nb = re.subn(r'<div class="bg">.*?\n  </div>\n', f'<div class="bl rise" style="--d:2" data-interactive>{rows}<span class="bl-hint">→ 누르면 다음 사례</span></div>\n  <div class="bp rise" style="--d:3">{panels}</div>\n', t, count=1, flags=re.S)
assert nb == 1 and f'data-steps="{SHOW - 1}"' in t and f'조용한 버그 <span class="blue">{N_KO}</span>' in t
t = t.replace('<div class="kicker rise">대부분 에러 없이 틀린 숫자</div>',
              '<div class="kicker rise">%s에러 없이 틀린 숫자 · 실제 사례</div>' % ("" if SHOW <= 4 else "대부분 "), 1)
main = main[:x] + t + main[y:]
BUG_NOTES = [
    "첫째, 7월. 앞에서 본 7월 4일 토스페이 충전, 기억하시죠? 뱅크샐러드가 그 충전을 ‘이체’가 아니라 <b>‘지출’로 줘서</b>, 사실은 세고 있었어요. 1년치를 불러왔더니 7월이 659만원이었는데, 이렇게 통장에서 토스페이와 트래블월렛으로 <b>충전한 돈 세 건, 124만원</b>이 섞여 있었습니다. 제가 ‘7월이 600을 넘을 리 없다’고 해서 찾았고, 빼고 나니 535만원이었어요.",
    "(→) 둘째, 9월 15일. 통신비 23,100원이 빠져나갔는데 고정비 화면에선 안 나간 걸로 나왔어요. 통장에 ‘SK텔레콤’이 <b>폭이 넓은 글자</b>로 찍혀 와서, 규칙이 같은 글자로 못 알아본 거였습니다.",
    "(→) 셋째, 매달 나가는 쿠팡 와우 멤버십 7,890원이 쇼핑으로 잡혔어요. 규칙은 위에서부터 처음 맞는 걸 쓰는데 <b>‘쿠팡’이 먼저 걸렸거든요.</b>",
    "(→) 넷째, 가게 이름 대신 NHNKCP 같은 <b>결제대행사 이름</b>만 오는 결제가 있었어요. 뭘 샀는지 알 수 없어서 ‘기타’로 둡니다.",
    "(→) 다섯째, 9월 1일 아침에 코드는 그대로인데 테스트 다섯 개가 한꺼번에 실패했어요. 테스트가 ‘이번 달’을 오늘 날짜로 골라서, <b>8월 데이터가 갑자기 지난달</b>이 된 거였습니다.",
    "(→) 여섯째, 9월 2일 “연동이 안 되는 것 같다”. 버그가 아니라 이름은 ‘매시간’인데 <b>실제로는 3시간마다</b> 돌고 있었어요.",
]
main = set_notes(main, "s-bugs", ["돌아보면 이 프로젝트의 버그는 대부분 <b>에러 없이 틀린 숫자</b>였어요. 실제로 있었던 일을 하나씩 보겠습니다."]
                 + BUG_NOTES[:SHOW] + ["그래서 숫자가 이상하면 코드보다 <b>실제 데이터 한 건</b>부터 봅니다."])
main = main.replace("</style>", """
/* 30번 장: 왼쪽 목록 + 오른쪽 실제 사례(→ 한 번에 하나) */
#s-bugs .bl{position:absolute;left:72px;top:226px;width:380px;display:flex;flex-direction:column;gap:8px}
#s-bugs .bl-r{display:grid;grid-template-columns:30px 1fr;grid-template-rows:auto auto;align-items:center;column-gap:10px;padding:10px 14px;border-radius:14px;border:1px solid var(--line);background:#fff;text-align:left;cursor:pointer;opacity:.55;transition:opacity .3s,border-color .3s,background .3s,transform .3s var(--ease)}
#s-bugs .bl-r .n{grid-row:1 / 3;width:26px;height:26px;border-radius:50%;display:grid;place-items:center;background:var(--paper);font:700 13px/1 var(--display);color:var(--ink-3)}
#s-bugs .bl-r b{font:700 17px/1.2 var(--sans);color:var(--ink)}
#s-bugs .bl-r small{font:500 13px/1.3 var(--sans);color:var(--ink-3)}
#s-bugs .bl-hint{margin-top:4px;font:500 12px/1 var(--mono);color:var(--ink-4)}
#s-bugs .bp{position:absolute;left:484px;right:72px;top:226px;height:400px}
#s-bugs .bx{position:absolute;inset:0;display:none;flex-direction:column;gap:14px;padding:24px 28px;border-radius:20px;background:var(--paper);border:1px solid var(--line)}
#s-bugs .bx-tag{font:600 12px/1 var(--mono);letter-spacing:.08em;color:var(--blue)}
#s-bugs .bx-t{font:700 28px/1.25 var(--sans);letter-spacing:-.03em;color:var(--ink)}
#s-bugs .bx-fix{margin:auto 0 0;padding-top:14px;border-top:1px dashed var(--line-2);font:600 17px/1.4 var(--sans);color:var(--blue)}
#s-bugs .ex-rows{display:flex;flex-direction:column;gap:6px}
#s-bugs .ex-rows div{display:grid;grid-template-columns:110px 1fr auto;align-items:baseline;gap:12px;padding:10px 14px;border-radius:10px;background:#fff;border:1px solid var(--line)}
#s-bugs .ex-rows span{font:500 13px/1 var(--mono);color:var(--ink-3)}
#s-bugs .ex-rows em{font-style:normal;font:500 16px/1.3 var(--sans);color:var(--ink)}
#s-bugs .ex-rows b{font:800 18px/1 var(--display);font-variant-numeric:tabular-nums;color:var(--ink)}
#s-bugs .ex-res{display:flex;align-items:baseline;gap:12px;flex-wrap:wrap}
#s-bugs .ex-res s{font:700 22px/1 var(--display);color:var(--ink-4)}
#s-bugs .ex-res i{font-style:normal;color:var(--ink-4)}
#s-bugs .ex-res b{font:800 30px/1 var(--display);color:var(--blue)}
#s-bugs .ex-res small{font:500 13px/1 var(--sans);color:var(--ink-3)}
#s-bugs .ex-q{margin:0;font:500 18px/1.5 var(--sans);color:var(--ink-2)}
#s-bugs .ex-vs{display:flex;align-items:center;gap:18px}
#s-bugs .ex-vs div{display:flex;flex-direction:column;gap:8px;padding:14px 18px;border-radius:14px;background:#fff;border:1px solid var(--line)}
#s-bugs .ex-vs small{font:500 12px/1 var(--sans);color:var(--ink-3)}
#s-bugs .ex-vs b{font:800 26px/1.1 var(--sans);letter-spacing:-.01em;color:var(--ink)}
#s-bugs .ex-vs b.bad{color:#D92D20}
#s-bugs .ex-vs i{font-style:normal;font:700 30px/1 var(--display);color:#D92D20}
#s-bugs .ex-n{margin:0;font:500 15px/1.5 var(--sans);color:var(--ink-2)}
#s-bugs .ex-rule{margin:0;padding:0;list-style:none;display:flex;flex-direction:column;gap:8px}
#s-bugs .ex-rule li{display:flex;align-items:baseline;gap:10px;padding:10px 14px;border-radius:10px;background:#fff;border:1px solid var(--line);font:500 16px/1.3 var(--sans)}
#s-bugs .ex-rule li em{margin-left:auto;font-style:normal;font:600 13px/1 var(--sans)}
#s-bugs .ex-rule li.no{color:var(--ink-3)}
#s-bugs .ex-rule li.no em{color:#D92D20}
#s-bugs .ex-rule li.yes em{color:var(--blue)}
""" + "".join(f'#s-bugs[data-cur="{i}"] .bx[data-b="{i}"]{{display:flex;animation:rise .55s var(--ease) both}}\n'
              f'#s-bugs[data-cur="{i}"] .bl-r[data-b="{i}"]{{opacity:1;border-color:var(--blue);background:var(--blue-soft);transform:translateX(6px)}}\n'
              f'#s-bugs[data-cur="{i}"] .bl-r[data-b="{i}"] .n{{background:var(--blue);color:#fff}}\n' for i in range(SHOW)) + """
</style>""", 1)
# 목록을 누르면 그 사례로(발표 엔진의 go()로 같은 장의 단계만 바꾼다)
BUGS_JS = """
  // 30번 장: 목록을 누르면 그 사례로
  hooks['s-bugs'] = {
    enter: function(s){ $$('.bl-r', s).forEach(function(b){ b.onclick = function(e){ e.stopPropagation(); go(slides.indexOf(s), +b.dataset.b); b.blur(); }; }); },
    leave: function(){}
  };
"""
assert main.count("  function svgs(s, run){") == 1
main = main.replace("  function svgs(s, run){", BUGS_JS + "\n  function svgs(s, run){", 1)

# ── 4차 검토 반영(2026-09-28, 사용자 "전부 다 고쳐줘") ──
# 장끼리 앞뒤가 안 맞던 곳, 화면·대사의 개발 용어, 흐름, 발표 날짜가 바뀌어도 맞게('오늘/지금' → '9월 27일 기준').
# (5·6번 버그 빼기·29번 단계·28번 제목·버튼 대사 같은 이 파일 안의 장은 그 자리에서 고쳤다. 메일 여정 글자는 build_v5.py)
R = [
    # 1번 표지: 7월 금액은 2번 장에서 처음 공개(표지엔 '박살'만), 대사의 '그래서' 반복 정리
    ("s-poster", '<div class="sm-tag fade" style="--d:16">2026년 7월 · 한 달 <b>5,348,947원</b></div>',
                 '<div class="sm-tag fade" style="--d:16">2026년 7월 · <b>박살</b></div>'),
    # 4번: 작은 제목을 바꿨는데 대사에 남은 '귀엽고', 화면의 opacity
    ("s-widget", "매일 보는 화면이니 <b>귀엽고 제 폰에 어울리게</b> 만들고", "매일 보는 화면이니 <b>제가 원하는 디자인으로, 제 폰에 어울리게</b> 만들고"),
    ("s-widget", "완전 투명(<code>opacity 0</code>)으로 두면", "완전 투명(투명도 <code>0</code>)으로 두면"),
    ("s-widget", "→ <code>opacity 0.001</code>로 줘서", "→ 투명도를 <code>0.001</code>로 줘서"),
    # 6·7번: CODEF가 뭔지 한 줄, 대가 줄을 화면(카드사·은행 … 계좌번호)과 같게, '라이브' → '첫 성공'
    ("s-act1", '<p class="dv-sub rise" style="--d:2">스크래핑 API로 첫 라이브까지</p>', '<p class="dv-sub rise" style="--d:2">대신 로그인하는 서비스로 첫 성공까지</p>'),
    ("s-routes", "결국 CODEF 스크래핑을 골랐습니다. 제일 큰 이유는",
                 "결국 CODEF를 골랐습니다. <b>제 카드사·은행 로그인 정보로 대신 접속해서 내역을 가져오는 서비스</b>예요. 제일 큰 이유는"),
    ("s-routes", "대가는 카드사 로그인 정보, 그러니까 아이디와 비밀번호, 카드번호와 카드 비밀번호까지 맡기는 것이었습니다.",
                 "대가는 그 로그인 정보, 그러니까 카드사·은행 아이디와 비밀번호, 카드번호와 카드 비밀번호, 계좌번호까지 맡기는 것이었습니다."),
    ("s-live", 'data-title="첫 라이브 1,660,993원"', 'data-title="첫 성공 1,660,993원"'),
    # 9번: '연장 비용을 받았다'는 돈을 받은 것처럼 들림
    ("s-800", '<div class="kicker rise">2026-09-24 · CODEF 정식 서비스 연장</div>', '<div class="kicker rise">2026-09-24 · CODEF 정식 서비스 요금</div>'),
    ("s-800", "CODEF에서 정식 서비스 연장 비용을 받았습니다.", "CODEF에서 정식 서비스 요금 안내를 받았습니다."),
    # 10번: 대사의 개발 용어
    ("s-1500", '<div class="kicker rise">같은 날 밤, 라이브까지</div>', '<div class="kicker rise">같은 날 밤, 새 길로</div>'),
    ("s-1500", "목표는 집계 로직과 카테고리와 iOS 앱은 그대로 두고, 서버가 앱에 넘기는 요약 형식도 그대로 둬서 앱 수정 없이 데이터 경로만 바꾸는 것이었습니다. 그날 밤까지 뱅크샐러드 경로 실측, 문자 파서, AI 보완, 해외결제까지 라이브에 올렸습니다.",
               "목표는 <b>앱은 그대로 두고, 데이터를 가져오는 길만 바꾸는 것</b>이었습니다. 계산 규칙과 카테고리, 서버가 앱에 넘기는 요약 모양까지 그대로 둬서 앱은 고칠 필요가 없게요. 그날 밤까지 뱅크샐러드 불러오기, 문자 읽기, AI 도움, 해외결제까지 실제 서버에 올렸습니다."),
    ("s-act2", "8/26 첫 라이브 · CODEF · 카드 한 장", "8/26 첫 성공 · CODEF · 카드 한 장"),
    # 12번: 규칙 파서 · 병합 · GET 주소, 대사는 5번 장에서 본 길을 다시 설명하지 않게
    ("s-layers", "<b>규칙 파서</b><small>줄 모양으로</small>", "<b>문자 읽기</b><small>줄 모양으로</small>"),
    ("s-layers", '<div class="mg pop" style="--d:9">병합</div>', '<div class="mg pop" style="--d:9">합치기</div>'),
    ("s-layers", "<small>GET /expense-summary</small>", "<small>앱이 부를 때마다 계산</small>"),
    ("s-layers", "아래는 <b>실시간 층</b>입니다. 카드나 은행 문자가 오면 아이폰 단축어가 서버로 보내고, 규칙 파서가 읽고, 못 읽은 것만 AI가 돕습니다.",
                 "아래는 <b>실시간 층</b>입니다. 결제 문자를 규칙대로 읽고, 못 읽은 것만 AI가 돕습니다."),
    # 14번: '하루 캐시', 실제 청구 30,180원(카드 기록) — 추정 30,189원과 9원 차이
    ("s-fx", '<div class="fx-rate rise" style="--d:18">1 USD = 1,364.77원 · 당일 환율 · 하루 캐시</div>',
             '<div class="fx-rate rise" style="--d:18">1 USD = 1,364.77원 · 당일 환율</div>\n'
             '    <div class="fx-rate rise" style="--d:20">나중에 온 실제 청구 <b style="color:var(--blue)">30,180원</b> · 추정과 9원 차이</div>'),
    ("s-fx", "환율은 하루 단위로 캐시하고, 한 곳이 실패하면 다른 곳을 씁니다.", "환율은 하루에 한 번만 받아 두고, 한 곳이 안 되면 다른 곳에서 받습니다."),
    ("s-fx", "금액이 5% 안이면 짝지어 추정액을 뺍니다.</p>", "금액이 5% 안이면 짝지어 추정액을 뺍니다. 이 결제는 실제로 <b>30,180원</b>이 청구돼서, 추정과 9원 차이였어요.</p>"),
    # 16번: 작은 제목이 7월 사례와 안 맞음, '두 데이터'가 뭔지, 예상치 · 레코드
    ("s-xfer", '<div class="kicker rise">같은 9월, 두 데이터 비교</div>', '<div class="kicker rise">무엇을 지출로 셀까</div>'),
    ("s-xfer", "예상치와 원 단위까지 일치</span>", "따로 계산한 값과 원 단위까지 일치</span>"),
    ("s-xfer", "<p>같은 9월을 두 데이터로 비교해 보니 차이가 있었습니다.</p>", "<p>CODEF와 뱅크샐러드로 같은 9월을 비교해 보니 숫자가 달랐습니다.</p>"),
    ("s-xfer", "엑셀 144행에서 레코드 100건, <b>216만 8,586원</b>으로 예상치와 원 단위까지 맞았습니다.",
               "엑셀 144행에서 지출 100건, <b>216만 8,586원</b>으로 따로 계산해 둔 값과 원 단위까지 맞았습니다."),
    # 18번: 3막 날짜가 2막(9/24 —)보다 앞서 시작해 보임
    ("s-act3", '<div class="kicker rise">3막 · 9/13 — 9/27</div>', '<div class="kicker rise">3막 · 9월</div>'),
    ("s-act3", "9월 13일부터 27일까지 만든 화면들이에요.", "9월에 만든 화면들이에요."),
    # 19·20·21번: 청중은 마우스를 못 올린다(발표자가 올리면서), 표지에서 뺀 '이름 가림' 안내
    ("s-screens", "<p>지금 보이는 화면은 전부 실제 앱을 시뮬레이터에서 찍은 것이고, 이름만 가렸습니다. 마우스를 올리면 하나씩 들어 올려 볼 수 있습니다.</p>",
                  "<p>지금 보이는 화면은 전부 실제 앱을 시뮬레이터에서 찍은 겁니다. (마우스를 올리면서) 이렇게 하나씩 들어 올려 볼 수 있어요.</p>"),
    ("s-curve", "지난달 같은 날이 나오는데, 여기서도 마우스를 올려 보실 수 있습니다.", "지난달 같은 날이 나옵니다. (마우스를 올리면서) 이렇게요."),
    ("s-curve", "<p>오늘 기준으로 <b>", "<p>9월 27일 기준으로 <b>"),
    ("s-cal", "칸에 마우스를 올리면 금액이 보입니다.", "(칸에 마우스를 올리면서) 이렇게 금액이 보여요."),
    ("s-cal", "해시로만 색을 고르면", "이름으로 자동으로 색을 고르면"),
    # 22번: 파일 이름 빼기, 제목('카테고리가 아니라 가게 이름으로')의 예시 한 줄
    ("s-fixed", '<div class="kicker rise">고정비 · categories.js</div>', '<div class="kicker rise">고정비</div>'),
    ("s-fixed", '<span class="pill rise" style="--d:8">카카오페이 핸드폰 요금 → 금액 6–8만원으로 구분</span>',
                '<span class="pill rise" style="--d:7">‘쇼핑’ 전체 ✕ → ‘쿠팡(와우 멤버십)’ 7,890원만</span>\n'
                '      <span class="pill rise" style="--d:8">카카오페이 핸드폰 요금 → 금액 6–8만원으로 구분</span>'),
    ("s-fixed", "고정비는 <b>카테고리가 아니라 가게 이름</b>으로 잡습니다. 목록은",
                "고정비는 <b>카테고리가 아니라 가게 이름</b>으로 잡습니다. 예를 들어 ‘쇼핑’을 고정비로 잡으면 쿠팡에서 산 물건까지 전부 고정비가 되니까, <b>‘쿠팡(와우 멤버십)’이라는 이름</b>으로 매달 7,890원만 집어요. 목록은"),
    ("s-fixed", "이번 달은 여덟 개 중 여섯 개가 나갔고", "9월은 27일까지 여덟 개 중 여섯 개가 나갔고"),
    # 25번: POST 주소, 인용을 화면과 같게, 버튼이 앞(15번)에 먼저 나온 걸 잇기, '없앰'·'끕니다'는 아직 결정만 된 일
    ("s-import", '<div class="kicker rise">POST /expense-import</div>', '<div class="kicker rise">「뱅크샐러드 불러오기」 버튼</div>'),
    ("s-import", '<span class="pill solid lg">정기 확인 → 없앰</span>', '<span class="pill solid lg">정기 확인 → 버튼으로</span>'),
    ("s-import", "<p>“방금 내보냈는데 왜 갱신이 안 되지?” 원래는", "<p>앞에서 본 「뱅크샐러드 불러오기」 버튼은 처음엔 없었습니다. “방금 내보냈는데 왜 안 보이지?” 원래는"),
    ("s-import", "스케줄은 새 앱을 폰에 설치하고 버튼을 확인한 뒤에 끕니다.", "정기 확인은 폰에서 버튼이 잘 되는 걸 보고 끄기로 했습니다."),
    # 26번: 주소 모양 빼기, 월 평균이 2번 장(389만, 올해 1–8월)과 기간이 다름(357.8만 = 작년 10월–올해 8월), 어려운 문장 빼기
    ("s-months", '<span class="pill solid mono" data-step="1">?month=2026-07</span>', '<span class="pill solid" data-step="1">7월을 고르면</span>'),
    ("s-months", "원장 보관 기간을 70일에서 13개월로 늘렸고, 첫 불러오기가 1일부터가 아니면 그 달은 일부라 뺍니다. 월 평균은 357.8만원이고, 7월이 가장 많았습니다. 막대에 마우스를 올리면 금액이 보입니다.",
                 "원장 보관 기간은 70일에서 13개월로 늘렸어요. 7월이 가장 많았고, (막대에 마우스를 올리면서) 이렇게 금액이 보입니다. 화면의 월 평균 357.8만원은 작년 10월부터 잡은 거라, 앞에서 본 올해 평균 389만원과는 기간이 달라요."),
    # 27번(4막 구분 장)·31·32번: 발표 날짜가 바뀌어도 맞게
    ("s-act4", "지금 이번 달 지출은 214만 8,200원이에요.", "9월 27일 기준 이번 달 지출은 214만 8,200원이에요."),
    # 29번: 화면의 개발 용어(단계 이름 '라이브' 포함)
    ("s-flow", "<small>preflight.html<br>2,288줄 · 폰 폭</small>", "<small>HTML 목업<br>2,288줄 · 폰 폭</small>"),
    ("s-flow", "<small>worker/src<br>91개</small>", "<small>계산 코드<br>테스트 91개</small>"),
    ("s-flow", "<b>라이브</b><small>mock → 반영<br>401 · 400 · 200</small>", "<b>실제 서버</b><small>가짜 서버 → 반영<br>막힘 · 거절 · 통과</small>"),
    ("s-flow", "<small>xcodebuild<br>시뮬레이터</small>", "<small>앱 빌드<br>시뮬레이터</small>"),
    # 31번: −125,000은 앞 숫자와의 차이가 아님(219만 8,775 → 214만 8,200은 −50,575, 그 사이 7만 4,425원을 더 씀)
    ("s-motif", '<div class="w">첫 라이브</div>', '<div class="w">첫 성공</div>'),
    ("s-motif", "<p>9/1–24 엑셀 144행 → 레코드 100건, 예상치와 원 단위까지 일치</p>", "<p>9/1–24 엑셀 144행 → 지출 100건, 따로 계산한 값과 원 단위까지 일치</p>"),
    ("s-motif", '<span class="d">9/27 · 지금</span>', '<span class="d">9/27</span>'),
    ("s-motif", '<p>1년치 원장 1,849건 · 친구에게 돌려받은 125,000원을 뺀 이번 달 지출</p><span class="pill blue mono src">−125,000</span>',
                '<p>그 사이 쓴 74,425원은 더하고, 친구에게 돌려받은 125,000원은 뺀 이번 달 지출</p><span class="pill blue mono src">돌려받은 돈 −125,000</span>'),
    ("s-motif", "8월 26일 첫 라이브는 <b>166만 993원</b>.", "8월 26일 첫 성공은 <b>166만 993원</b>."),
    ("s-motif", "<b>216만 8,586원</b>. 예상치와 원 단위까지 맞았습니다.", "<b>216만 8,586원</b>. 따로 계산해 둔 값과 원 단위까지 맞았습니다."),
    ("s-motif", "(→) 그리고 오늘, 친구에게 돌려받은 돈까지 빼서 <b>214만 8,200원</b>입니다.",
                "(→) 그리고 9월 27일에는 <b>214만 8,200원</b>. 그 사이 쓴 돈이 더해지고, 친구에게 돌려받은 12만 5천원은 뺀 숫자예요."),
    ("s-return", "9월은 아직 진행 중 · 이달 예상은", "9월 27일 기준 · 이달 예상은"),
    ("s-return", "아직 9월이 끝나지 않아서 다 붙었다고 하기엔 이르지만,", "이 자료를 만든 27일엔 9월이 아직 남아 있어서 다 붙었다고 하기엔 이르지만,"),
]
for sid, a, b in R:
    main = in_sec(main, sid, a, b)
main = set_notes(main, "s-poster", [
    "안녕하세요, 김일섭입니다. 오늘 발표 제목은 <b>“박살난 경제 관념 되찾기 프로젝트”</b>입니다.",
    "오른쪽 동전처럼, 제 경제 관념은 <b>박살이 났습니다.</b> 얼마나 박살 났는지는 바로 보여 드릴게요.",
    "그걸 고치려고 고른 수리 방법이 아이폰 위젯입니다. 저는 개발이 처음이었고, Claude Code와 함께 한 달 동안 앱과 위젯을 만들었어요. 오늘 나오는 금액은 전부 제 실제 데이터입니다."])
# 13번: 개발자 형식(JSON) 결과 대신 쉬운 칸(14번 AI 장을 쉽게 바꿀 때와 같은 방식)
x, y = span(main, "s-journey")
t, n = re.subn(r'<div class="jr-rec" data-step="1">.*?</div>',
               '<div class="jr-rec" data-step="1"><span class="k">금액</span>  <span class="v">1,500원</span>\n'
               '<span class="k">가게</span>  <span class="v">마노핀익스프레스신림</span>\n'
               '<span class="k">카드</span>  <span class="v">현대카드</span>\n'
               '<span class="k">시각</span>  <span class="v">받은 시각으로 추정</span></div>', main[x:y], count=1, flags=re.S)
assert n == 1
main = main[:x] + t + main[y:]
# 22번은 예시 알약이 하나 늘어서 위로 조금 올리고, 30번은 목록이 넷이라 줄을 키워 오른쪽 사례 칸과 높이를 맞춘다
main = main.replace("</style>", """
#s-fixed .fx{top:96px !important}
#s-fixed .fx-rules{gap:8px !important}
""" + ("#s-bugs .bl-r{padding:24px 16px !important}\n" if SHOW <= 4 else "") + "</style>", 1)

# ── 뺀 장면 모음 ──
removed = src
for sid in all_ids(src):
    if sid not in REMOVE:
        removed, _ = cut(removed, sid)
COVER = """<section class="slide tone-blue divider" id="s-removed" data-title="뺀 장면 모음" data-act="보관">
  <div class="dv-no">＋</div>
  <div class="dv-txt">
    <div class="kicker rise">보관용 · 2026-09-27</div>
    <h2 class="dv-title rise" style="--d:1">본편에서 뺀 장면</h2>
    <p class="dv-sub rise" style="--d:2">%d장 · 원래 순서대로 · 다시 쓰려면 build_v6.py의 REMOVE에서 빼기</p>
  </div>
  <aside class="notes"><p>본편(deck.html)에서 뺀 장면만 모은 파일입니다: %s.</p></aside>
</section>
""" % (len(REMOVE), " · ".join(re.search(r'id="' + i + r'" data-title="([^"]+)"', src).group(1) for i in REMOVE))
first, _ = span(removed, REMOVE[0])
removed = removed[:first] + COVER + removed[first:]
removed = removed.replace("<title>지출 위젯 개발기</title>", "<title>지출 위젯 개발기 · 뺀 장면</title>")


# ── '원장' → '지출 기록' ('가계부'는 뱅크샐러드 엑셀 시트 이름 '가계부 내역'과 겹쳐서 헷갈림. 받침이 같아 조사는 그대로)
# n8n 노드 이름은 실제 이름이라 그대로
def plain(s):
    return s.replace("원장 갱신 · 집계", "\0NODE\0").replace("원장", "지출 기록").replace("\0NODE\0", "원장 갱신 · 집계")


main, removed = plain(main), plain(removed)


# ── 모든 장 오른쪽 아래 워터마크(사용자 요청 "매 페이지 워터마크 작성자 : 김일섭") ──
def watermark(s):
    s = s.replace("</style>", """
.wm{position:absolute;right:26px;bottom:14px;z-index:6;font:500 11px/1 var(--mono);letter-spacing:.06em;color:var(--ink-3);opacity:.55;pointer-events:none}
.tone-blue .wm,.tone-navy .wm{color:#fff;opacity:.5}
</style>""", 1)
    return re.sub(r'(<section class="slide[^"]*" id="[^"]+"[^>]*>)', r'\1\n  <div class="wm" aria-hidden="true">작성자 : 김일섭</div>', s)


main, removed = watermark(main), watermark(removed)


# ── 하단 막대에서 대사·발표자·레이저·? 버튼 숨기기(사용자 요청 "이거 없애줘") ──
# 버튼 요소는 남겨 둔다(발표 엔진이 이벤트를 붙임). 키보드 N·P·L·?는 발표자용으로 그대로 동작.
# 좁은 세로 화면에서 대사가 자동으로 펼쳐지던 것도 N을 눌렀을 때만 보이게.
def hide_tools(s):
    return s.replace("</style>", """
#notesBtn,#presBtn,#laserBtn,#helpBtn,.bar .sep{display:none !important}
@media (max-width: 760px) and (orientation: portrait){ .app:not(.show-notes) .notes-panel{display:none !important} }
</style>""", 1)


main, removed = hide_tools(main), hide_tools(removed)

(HERE / "deck.html").write_text(main, encoding="utf-8")
(HERE / "deck-removed.html").write_text(removed, encoding="utf-8")
print("본편:", len(all_ids(main)), "장 · 뺀 장면:", len(all_ids(removed)), "장")
