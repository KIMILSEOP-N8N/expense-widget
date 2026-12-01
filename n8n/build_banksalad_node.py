#!/usr/bin/env python3
"""worker/src + n8n/banksalad/*.js → 라이브 데이터 워크플로우(sF4JFPmt1xsTkSEE)의 Code 노드 8개에 반영.

  python3 n8n/build_banksalad_node.py            # 바뀌는 노드만 출력 (dry-run)
  python3 n8n/build_banksalad_node.py --apply    # 실제 반영

계산 로직은 worker/src 가 정본이다. n8n 노드를 손으로 고치면 다음 실행 때 덮어써진다.
PUT 에는 name/nodes/connections/settings 네 필드만 보낸다(읽기 전용 필드를 보내면 400).
n8n API 키는 ~/.claude.json 의 n8n-mcp 설정에서 읽는다(업무 자동화까지 제어하는 관리자 키 — 출력 금지).

라이브에 접속하기 전에 생성된 코드를 먼저 검사하고, 문제가 있으면 dry-run이든 --apply든 멈춘다:
  · 못 벗긴 import/export (한 줄짜리 import, `export const|function|let|class`만 벗길 수 있다)
  · 파일끼리 겹치는 최상위 이름 — 한 노드에 이어 붙이므로 const/let은 문법 오류가 되고,
    function은 오류 없이 뒤엣것이 조용히 덮어쓴다(그래서 문법 검사만으로는 못 잡는다)
  · 문법 오류 (`node --check`)
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
import urllib.request
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "worker" / "src"
NODES = ROOT / "n8n" / "banksalad"
BASE = "https://n8n-production-66d8.up.railway.app"
WORKFLOW_ID = "sF4JFPmt1xsTkSEE"
LIB_MODULES = ["categories.js", "normalize.js", "banksalad.js", "sms.js", "aggregate.js", "plan.js", "merge.js", "marks.js"]
HEADER = ("// ⚠ 이 노드의 라이브러리 부분은 worker/src 에서 생성합니다(n8n/build_banksalad_node.py). "
          "직접 고치지 말고 worker/src 를 고친 뒤 다시 생성하세요.\n\n")


def inline(path: str) -> str:
    code = (SRC / path).read_text()
    code = re.sub(r"^import .*?;\s*$", "", code, flags=re.M)
    code = re.sub(r"^export (const|function|async function|let|class) ", r"\1 ", code, flags=re.M)
    return f"// ── worker/src/{path} ──\n" + code


def build() -> dict:
    lib = HEADER + "\n".join(inline(p) for p in LIB_MODULES) + "\n"
    sms_common = (NODES / "sms-common.js").read_text() + "\n"
    return {
        "원장 갱신 · 집계": lib + (NODES / "ledger-adapter.js").read_text(),
        "문자 반영": lib + sms_common + (NODES / "sms-adapter.js").read_text(),
        "AI 결과 반영": lib + sms_common + (NODES / "ai-adapter.js").read_text(),
        "예산 저장": lib + (NODES / "budget-adapter.js").read_text(),
        "표시 저장": lib + (NODES / "marks-adapter.js").read_text(),
        "캐시에서 읽기": lib + (NODES / "summary-adapter.js").read_text(),
        "zip 풀기": (NODES / "zip-decrypt.js").read_text(),
        "첨부 정보": (NODES / "attachment-info.js").read_text(),
    }


# 검사용: 각 노드가 어떤 파일들로 만들어지는지 (build()와 같은 조합 — 둘을 같이 고칠 것)
_LIB = [f"worker/src/{p}" for p in LIB_MODULES]
_COMMON = ["n8n/banksalad/sms-common.js"]
NODE_SOURCES = {
    "원장 갱신 · 집계": _LIB + ["n8n/banksalad/ledger-adapter.js"],
    "문자 반영": _LIB + _COMMON + ["n8n/banksalad/sms-adapter.js"],
    "AI 결과 반영": _LIB + _COMMON + ["n8n/banksalad/ai-adapter.js"],
    "예산 저장": _LIB + ["n8n/banksalad/budget-adapter.js"],
    "표시 저장": _LIB + ["n8n/banksalad/marks-adapter.js"],
    "캐시에서 읽기": _LIB + ["n8n/banksalad/summary-adapter.js"],
    "zip 풀기": ["n8n/banksalad/zip-decrypt.js"],
    "첨부 정보": ["n8n/banksalad/attachment-info.js"],
}
TOP_LEVEL_DECL = re.compile(r"^(?:async\s+function\*?|function\*?|const|let|var|class)\s+([A-Za-z_$][\w$]*)", re.M)
MODULE_SYNTAX = re.compile(r"^[ \t]*(?:import|export)\b.*$", re.M)


def source_text(src: str) -> str:
    return inline(src[len("worker/src/"):]) if src.startswith("worker/src/") else (ROOT / src).read_text()


def syntax_error(code: str) -> str | None:
    """n8n Code 노드는 본문을 async 함수 안에서 돌린다(최상위 return·await 허용) — 똑같이 감싸서 검사."""
    with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as f:
        f.write("(async function () {\n" + code + "\n});\n")
        path = Path(f.name)
    try:
        r = subprocess.run(["node", "--check", str(path)], capture_output=True, text=True)
    except FileNotFoundError:
        return "node를 찾을 수 없어 문법 검사를 못 했습니다(Node.js 필요)"
    finally:
        path.unlink(missing_ok=True)
    if r.returncode == 0:
        return None
    lines = [l for l in r.stderr.splitlines() if l.strip() and not l.startswith("Node.js v")]
    return " / ".join(lines)[:400] or "알 수 없는 문법 오류"


def validate(built: dict) -> dict:
    """노드 이름 → 문제 목록(없으면 빈 목록)."""
    problems = {}
    for node, code in built.items():
        found = []
        leftover = [l.strip()[:80] for l in MODULE_SYNTAX.findall(code)]
        if leftover:
            found.append("벗기지 못한 import/export: " + " | ".join(leftover[:3]))
        where = defaultdict(list)
        for src in NODE_SOURCES[node]:
            for name in TOP_LEVEL_DECL.findall(source_text(src)):
                where[name].append(src)
        for name, srcs in where.items():
            if len(srcs) > 1:
                found.append(f"최상위 이름 `{name}`이 겹침: {', '.join(srcs)}")
        err = syntax_error(code)
        if err:
            found.append("문법 오류: " + err)
        problems[node] = found
    return problems


def api(method: str, path: str, key: str, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(f"{BASE}{path}", data=data, method=method,
                                 headers={"X-N8N-API-KEY": key, "Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(req))


def main():
    wanted = build()
    if set(wanted) != set(NODE_SOURCES):
        sys.exit("build()와 NODE_SOURCES의 노드 목록이 다릅니다 — 둘을 같이 고치세요")
    problems = validate(wanted)
    if any(problems.values()):
        print("⛔ 생성된 코드에 문제가 있어 라이브에 접속하지 않고 멈춥니다:")
        for node, found in problems.items():
            for p in found:
                print(f"  [{node}] {p}")
        sys.exit(1)
    print(f"검사 통과: 노드 {len(wanted)}개 — import/export 잔여 없음, 최상위 이름 중복 없음, 문법 정상")

    key = json.loads((Path.home() / ".claude.json").read_text())["projects"]["/Users/green/Documents/my-project"]["mcpServers"]["n8n-mcp"]["env"]["N8N_API_KEY"]
    wf = api("GET", f"/api/v1/workflows/{WORKFLOW_ID}", key)
    changed = []
    for node in wf["nodes"]:
        if node["name"] in wanted and node["parameters"].get("jsCode") != wanted[node["name"]]:
            node["parameters"]["jsCode"] = wanted[node["name"]]
            changed.append(node["name"])
    missing = set(wanted) - {n["name"] for n in wf["nodes"]}
    if missing:
        sys.exit(f"워크플로우에 노드가 없습니다: {missing}")
    print("바뀌는 노드:", changed or "없음")
    if not changed or "--apply" not in sys.argv:
        return
    api("PUT", f"/api/v1/workflows/{WORKFLOW_ID}", key, {k: wf[k] for k in ("name", "nodes", "connections", "settings")})
    after = api("GET", f"/api/v1/workflows/{WORKFLOW_ID}", key)
    ok = all(n["parameters"].get("jsCode") == wanted[n["name"]] for n in after["nodes"] if n["name"] in wanted)
    print("반영 완료" if ok else "⚠ 반영 후 내용이 다릅니다 — 확인 필요", "| active:", after["active"])


if __name__ == "__main__":
    main()
