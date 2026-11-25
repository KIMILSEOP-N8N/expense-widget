# -*- coding: utf-8 -*-
"""발표자료의 장마다 화면 글자와 대사를 뽑는다 — 검토, 고치기 전후 비교, 발표 시간 어림용.

  python3 extract_text.py > 전.txt              # deck.html(기본) → 표준 출력
  python3 extract_text.py deck-removed.html     # 다른 파일
  python3 extract_text.py --time                # 대사 음절 수로 발표 시간 어림(분당 270~320음절)
  python3 extract_text.py --check               # 페이지 안 <script>를 node --check로 문법 검사

고치기 전에 한 번, 고친 뒤 한 번 뽑아서 diff하면 의도한 곳만 바뀌었는지 볼 수 있다.
JS가 나중에 넣는 글자(15번 메일 여정의 설명 8줄 = build_v5.py MFTX, 5번 위젯 숫자 애니메이션)는 안 잡힌다.
"""
import html as H
import re
import signal
import subprocess
import sys
import tempfile
from pathlib import Path

signal.signal(signal.SIGPIPE, signal.SIG_DFL)  # `| head`로 잘라 봐도 오류 없이
HERE = Path(__file__).resolve().parent
args = [a for a in sys.argv[1:] if not a.startswith("--")]
page = (HERE / (args[0] if args else "deck.html")).read_text(encoding="utf-8")

if "--check" in sys.argv:
    js = "\n;\n".join(re.findall(r"<script>(.*?)</script>", page, re.S))
    with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False, encoding="utf-8") as f:
        f.write(js)
    r = subprocess.run(["node", "--check", f.name], capture_output=True, text=True)
    print("JS 문법 OK" if r.returncode == 0 else r.stderr)
    sys.exit(r.returncode)

secs = list(re.finditer(r'<section\b[^>]*class="[^"]*\bslide\b[^"]*"[^>]*>', page))
syllables = 0
for i, m in enumerate(secs):
    block = page[m.start():(secs[i + 1].start() if i + 1 < len(secs) else len(page))]
    tag = m.group(0)
    get = lambda k: (re.search(k + r'="([^"]*)"', tag) or [None, ""])[1]
    nm = re.search(r'<aside class="notes">(.*?)</aside>', block, re.S)
    notes = [H.unescape(re.sub(r"<[^>]+>", "", p)).strip() for p in re.findall(r"<p>(.*?)</p>", nm.group(1), re.S)] if nm else []
    said = " ".join(notes)
    syllables += len(re.findall(r"[가-힣]", said)) + 2 * len(re.findall(r"[A-Za-z]+", said)) + 1.5 * len(re.findall(r"\d", said))
    if "--time" in sys.argv:
        continue
    body = block.replace(nm.group(0), "") if nm else block
    body = re.sub(r"<style.*?</style>|<script.*?</script>|<svg.*?</svg>", " ", body, flags=re.S)
    body = re.sub(r"<br\s*/?>", " / ", body)
    body = re.sub(r"</(div|p|li|h1|h2|h3|span|b|small|em|i|button|td|th)>", " | ", body)
    screen = re.sub(r"(\s*\|\s*)+", " | ", H.unescape(re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", body)))).strip()
    print(f"=== {i + 1}. {get('id')} · [{get('data-title')}] · {get('data-act')} · 단계 {get('data-steps') or 0}")
    print(f"[화면] {screen}")
    print("[대사]")
    for n in notes:
        print("  - " + n)
    print()

if "--time" in sys.argv:
    print(f"{len(secs)}장 · 대사 약 {int(syllables)}음절 → 약 {syllables / 320:.0f}~{syllables / 270:.0f}분(움직임·시연 시간은 별도)")
