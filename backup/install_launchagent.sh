#!/bin/bash
# 지출 기록 백업을 매일 21:00(+ 로그인할 때 한 번)에 돌리는 LaunchAgent 설치(다시 실행하면 스크립트·설정을 새로 덮어쓴다).
# 바탕화면(iCloud) 폴더는 백그라운드 작업이 못 읽을 수 있어서 실행용 사본을 ~/.local/share/expense-backup에 둔다.
# 지우려면: launchctl bootout gui/$(id -u)/com.kimilseop.expense-backup && rm ~/Library/LaunchAgents/com.kimilseop.expense-backup.plist
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DEST="$HOME/.local/share/expense-backup"
LABEL="com.kimilseop.expense-backup"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
mkdir -p "$DEST" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
cp "$HERE/backup_ledger.py" "$DEST/backup_ledger.py"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/usr/bin/python3</string><string>$DEST/backup_ledger.py</string></array>
  <key>RunAtLoad</key><true/>
  <key>StartCalendarInterval</key>
  <dict><key>Hour</key><integer>21</integer><key>Minute</key><integer>0</integer></dict>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string></dict>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/expense-backup.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/expense-backup.log</string>
</dict>
</plist>
EOF
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "설치됨: $LABEL (매일 21:00) · 로그 ~/Library/Logs/expense-backup.log"
