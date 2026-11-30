#!/bin/bash
# AC-1: main.test.ts gegen Wegwerf-Postgres unter 120 Lastprozessen
repo="$1"; scratch="$2"
cp "$repo/server/scripts/test-local.sh" "$scratch/t-main.sh"
sed -i '' "s#^server_dir=.*#server_dir=\"$repo/server\"#; s#^npm test#node --test test/main.test.ts#" "$scratch/t-main.sh"
for i in $(seq 1 120); do yes > /dev/null & done
echo "load before: $(uptime | sed 's/.*averages: //')"
sleep 20
echo "load at start: $(uptime | sed 's/.*averages: //')"
bash "$scratch/t-main.sh"; rc=$?
echo "load at end: $(uptime | sed 's/.*averages: //')"
kill $(jobs -p) 2>/dev/null; wait 2>/dev/null
echo "EXIT=$rc"
