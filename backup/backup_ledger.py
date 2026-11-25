# -*- coding: utf-8 -*-
"""지출 기록 백업 — 라이브 n8n 워크플로우(sF4JFPmt1xsTkSEE)의 staticData를 비공개 GitHub 저장소에 하루 한 번 올린다.

2026-11-26 사용자 요청("지출 기록 백업"). 1년치 지출 기록·받은 돈 체크·고정비·카테고리 바꾸기·지출에서 빼기·예산이
n8n 서버 안에만 있어서, 서버 데이터가 날아가면 앱에서 직접 체크한 것들은 되살릴 길이 없다.

- 읽기만 한다(n8n 관리자 API GET). 워크플로우는 건드리지 않는다.
- 백업 저장소: ~/expense-widget-backup (GitHub 비공개 KIMILSEOP-N8N/expense-widget-backup). 바뀐 게 있을 때만 커밋·푸시.
- 매일 21:00 LaunchAgent(com.kimilseop.expense-backup)가 돌린다. 맥이 꺼져 있었으면 다음에 깰 때 돈다.
- 실거래 내역·계좌번호 같은 개인정보가 들어 있다 — 저장소를 공개로 바꾸지 말 것.
- 실패하면 맥 알림을 띄우고, 로그인(맥을 켤 때)에도 한 번 돌아 마지막 성공이 3일 넘었으면 알린다(2026-11-26 "백업 실패해도 알 수 없음").

실행: python3 backup/backup_ledger.py      (손으로 한 번 돌려도 된다)
"""
import json
import subprocess
import sys
import urllib.request
from datetime import datetime, timezone, timedelta
from pathlib import Path

BASE = "https://n8n-production-66d8.up.railway.app"
WORKFLOW_ID = "sF4JFPmt1xsTkSEE"  # 지출위젯 라이브 — 읽기만
REPO = Path.home() / "expense-widget-backup"
KST = timezone(timedelta(hours=9))
# 백업할 것: 원장(지출·입금·표시·규칙·예산)과 문자 수집함. 다시 계산되는 요약 캐시·환율 캐시는 뺀다.
KEEP = ["ledger", "smsInbox"]
LAST_OK = Path.home() / ".local/share/expense-backup/last_success"
STALE_DAYS = 3


def notify(text: str):
    """맥 알림센터에 한 줄(실패해도 백업 동작엔 영향 없음)"""
    script = f'display notification {json.dumps(text, ensure_ascii=False)} with title "지출 위젯 백업"'
    subprocess.run(["osascript", "-e", script], capture_output=True)


def admin_key() -> str:
    cfg = json.loads((Path.home() / ".claude.json").read_text())
    return cfg["projects"]["/Users/green/Documents/my-project"]["mcpServers"]["n8n-mcp"]["env"]["N8N_API_KEY"]


def git(*args):
    return subprocess.run(["git", "-C", str(REPO), *args], check=True, capture_output=True, text=True).stdout.strip()


def main():
    req = urllib.request.Request(f"{BASE}/api/v1/workflows/{WORKFLOW_ID}", headers={"X-N8N-API-KEY": admin_key()})
    wf = json.load(urllib.request.urlopen(req, timeout=90))
    if wf.get("id") != WORKFLOW_ID:
        sys.exit("다른 워크플로우가 왔습니다 — 멈춤")
    data = (wf.get("staticData") or {}).get("global") or {}
    ledger = data.get("ledger")
    if not ledger or not ledger.get("records"):
        # 서버 데이터가 비어 있으면 백업을 덮어쓰지 않는다(빈 상태로 지난 백업을 지우지 않게)
        sys.exit("서버의 지출 기록이 비어 있습니다 — 백업을 덮어쓰지 않고 멈춤")
    out = {k: data[k] for k in KEEP if k in data}
    (REPO / "staticData.json").write_text(json.dumps(out, ensure_ascii=False, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    summary = {
        "백업 시각": datetime.now(KST).strftime("%Y-%m-%d %H:%M"),
        "지출 기록": len(ledger.get("records", [])),
        "문자": len(ledger.get("smsRecords", [])),
        "입금": len(ledger.get("deposits", [])),
        "받은 돈 체크": len(ledger.get("returnedMarks", [])),
        "지출에서 뺀 것": len(ledger.get("excludedMarks", [])),
        "카테고리 바꾸기": len(ledger.get("categoryRules", [])),
        "직접 추가한 고정비": len(ledger.get("fixedRules", [])),
        "마지막 뱅크샐러드": ledger.get("lastFile"),
    }
    if not git("status", "--porcelain", "staticData.json"):
        print("바뀐 것 없음", summary["백업 시각"])
        return
    (REPO / "latest.json").write_text(json.dumps(summary, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    git("add", "staticData.json", "latest.json")
    git("commit", "-q", "-m", f"백업 {summary['백업 시각']} · 지출 기록 {summary['지출 기록']}건")
    git("push", "-q", "origin", "main")
    print("백업 완료", json.dumps(summary, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
        LAST_OK.parent.mkdir(parents=True, exist_ok=True)
        LAST_OK.write_text(datetime.now(KST).isoformat())
    except BaseException as e:  # sys.exit 포함
        if isinstance(e, SystemExit) and not e.code:
            raise
        notify(f"백업 실패: {str(e)[:120]}")
        if LAST_OK.exists():
            days = (datetime.now(KST) - datetime.fromisoformat(LAST_OK.read_text().strip())).days
            if days >= STALE_DAYS:
                notify(f"마지막 백업이 {days}일 전이에요")
        raise
