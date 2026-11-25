# -*- coding: utf-8 -*-
"""발표자료(deck.html)를 n8n 웹훅 주소로 게시한다 — 로그인 없이 링크만으로 열리는 주소.

사용자 요청(2026-09-27): "이거 n8n 웹훅으로 주소 만들어줘 파일 올려서"
- 이미지(shots/*.jpg)는 data: URI로 HTML 안에 넣어 파일 하나로 만든다(웹훅 하나 = 응답 하나).
- 새 워크플로우 하나(웹훅 GET → Respond to Webhook, text/html)를 만들고 켠다. 경로는 추측할 수 없는 무작위 문자열.
- 만든 워크플로우 ID와 경로는 n8n_publish.json에 적어 두고, 다시 실행하면 같은 워크플로우의 HTML만 바꾼다(주소 유지).
- 같은 n8n에 지출위젯 라이브(sF4JFPmt1xsTkSEE)와 회사 업무 자동화가 같이 돈다 — 이 스크립트는 자기가 만든 워크플로우만 건드린다.
- API 키는 ~/.claude.json의 n8n-mcp 설정에서 읽는다(인스턴스 전체 관리자 키 — 출력 금지).

실행: python3 publish_n8n.py            (없으면 만들고, 있으면 갱신)
"""
import base64
import json
import re
import secrets
import sys
import urllib.request
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
BASE = "https://n8n-production-66d8.up.railway.app"
STATE = HERE / "n8n_publish.json"
NAME = "지출위젯 · 발표자료 웹 게시"
PROTECTED = {"sF4JFPmt1xsTkSEE"}  # 지출위젯 라이브 — 절대 건드리지 않음


def api(method, path, key, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(f"{BASE}{path}", data=data, method=method,
                                 headers={"X-N8N-API-KEY": key, "Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(req, timeout=60))


def bundle() -> str:
    """이미지를 줄여(폭 560px·품질 70) 한 번씩만 넣는다. 처음엔 2.6MB였는데 그걸 n8n에 저장한 직후
    인스턴스가 재시작돼서(업무 자동화와 같은 서버) 크기를 줄였다."""
    import subprocess
    import tempfile
    html = (HERE / "deck.html").read_text(encoding="utf-8")
    names = sorted(set(re.findall(r'src="shots/([a-z_]+)\.jpg"', html)))
    tmp = Path(tempfile.mkdtemp())
    imgs = {}
    for n in names:
        out = tmp / f"{n}.jpg"
        subprocess.run(["sips", "-Z", "1220", "--resampleWidth", "560", "-s", "formatOptions", "70",
                        str(HERE / "shots" / f"{n}.jpg"), "--out", str(out)], check=True, capture_output=True)
        imgs[n] = "data:image/jpeg;base64," + base64.b64encode(out.read_bytes()).decode()
    html = re.sub(r'src="shots/([a-z_]+)\.jpg"', r'data-img="\1"', html)
    assert 'src="shots/' not in html
    filler = ("<script>(function(){var M=" + json.dumps(imgs) + ";"
              "document.querySelectorAll('img[data-img]').forEach(function(i){i.src=M[i.dataset.img];});})();</script>\n")
    i = html.index("<script>")  # 발표 엔진보다 먼저 채운다(발표자 화면 미리보기가 복제할 때 이미 src가 있게)
    return html[:i] + filler + html[i:]


def nodes(html, path, webhook_id):
    return [
        {"parameters": {"path": path, "responseMode": "responseNode", "options": {}},
         "id": str(uuid.uuid4()), "name": "발표자료 웹훅", "type": "n8n-nodes-base.webhook", "typeVersion": 2,
         "position": [0, 0], "webhookId": webhook_id},
        {"parameters": {"respondWith": "text", "responseBody": html,
                        "options": {"responseHeaders": {"entries": [
                            {"name": "Content-Type", "value": "text/html; charset=utf-8"},
                            {"name": "Cache-Control", "value": "no-cache"},
                            {"name": "X-Robots-Tag", "value": "noindex, nofollow"}]}}},
         "id": str(uuid.uuid4()), "name": "발표자료 응답", "type": "n8n-nodes-base.respondToWebhook", "typeVersion": 1.1,
         "position": [260, 0]},
    ]


# 열람마다 실행 기록이 쌓이지 않게(같은 n8n의 다른 워크플로우 기록을 밀어내지 않도록)
SETTINGS = {"executionOrder": "v1", "saveDataSuccessExecution": "none", "saveManualExecutions": False}

CONNECTIONS = {"발표자료 웹훅": {"main": [[{"node": "발표자료 응답", "type": "main", "index": 0}]]}}


def main():
    html = bundle()
    print(f"묶은 HTML: {len(html.encode()) // 1024} KB (이미지 포함)")
    key = json.loads((Path.home() / ".claude.json").read_text())["projects"]["/Users/green/Documents/my-project"]["mcpServers"]["n8n-mcp"]["env"]["N8N_API_KEY"]

    if STATE.exists():
        st = json.loads(STATE.read_text())
        wid = st["workflowId"]
        assert wid not in PROTECTED
        wf = api("GET", f"/api/v1/workflows/{wid}", key)
        assert wf["name"] == NAME, f"이름이 다른 워크플로우({wf['name']}) — 멈춤"
        for n in wf["nodes"]:
            if n["name"] == "발표자료 응답":
                n["parameters"]["responseBody"] = html
        api("PUT", f"/api/v1/workflows/{wid}", key, {"name": wf["name"], "nodes": wf["nodes"], "connections": wf["connections"], "settings": SETTINGS})
        print("갱신 완료")
    else:
        existing = [w for w in api("GET", "/api/v1/workflows?limit=250", key)["data"] if w["name"] == NAME]
        if existing:
            sys.exit(f"같은 이름의 워크플로우가 이미 있습니다({existing[0]['id']}) — n8n_publish.json을 복구하고 다시 실행하세요")
        path = "deck-" + secrets.token_hex(12)
        wf = api("POST", "/api/v1/workflows", key, {"name": NAME, "nodes": nodes(html, path, str(uuid.uuid4())),
                                                     "connections": CONNECTIONS, "settings": SETTINGS})
        wid = wf["id"]
        api("POST", f"/api/v1/workflows/{wid}/activate", key)
        st = {"workflowId": wid, "path": path}
        STATE.write_text(json.dumps(st, ensure_ascii=False, indent=2))
        print(f"새 워크플로우 {wid} 만들고 켬")
    print(f"주소: {BASE}/webhook/{st['path']}")


if __name__ == "__main__":
    main()
