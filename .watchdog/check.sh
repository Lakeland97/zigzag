#!/bin/zsh
# Zigzag iOS port watchdog: the loop writes status.json after every merge; if it stops moving, say so.
project="/Users/user/Scripts/git/zigzag-ios"
status_file="$project/.watchdog/status.json"
log="$HOME/Library/Logs/zigzag-ios-watchdog.log"
interval=900
now=$(date +%s)
if [[ ! -f "$status_file" ]]; then
  echo "$(date -u +%FT%TZ) MISSING $status_file" | tee -a "$log"
  exit 1
fi
modified=$(stat -f %m "$status_file")
age=$(( now - modified ))
if (( age > interval * 2 )); then
  echo "$(date -u +%FT%TZ) STALE ${age}s $status_file" | tee -a "$log"
  tail -c 2000 "$status_file" >> "$log"
  osascript -e 'display notification "iOS port loop is stale" with title "zigzag-ios watchdog"' 2>/dev/null
  exit 2
fi
echo "$(date -u +%FT%TZ) ok age=${age}s" >> "$log"
exit 0
