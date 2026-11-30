#!/bin/bash
# AC-4: ./server/scripts/test-local.sh zehnmal hintereinander
cd "$1"
echo "# AC-4 $(date '+%Y-%m-%d %H:%M %Z')"
for i in $(seq 1 10); do
  out=$(./server/scripts/test-local.sh 2>&1); rc=$?
  echo "run $i exit=$rc $(echo "$out" | grep -E '^ℹ (pass|fail)' | tr '\n' ' ') load=$(uptime | sed 's/.*averages: //')"
  echo "$out" | grep -E '^✖ ' | sort -u
done
