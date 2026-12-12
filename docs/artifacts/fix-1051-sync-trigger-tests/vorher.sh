#!/bin/bash
cd "$1"
./scripts/sim.sh generate >/dev/null 2>&1
pids=(); for i in 1 2 3 4 5 6; do yes >/dev/null & pids+=($!); done
LOOSEENDS_TEST_ITERATIONS=10 ./scripts/sim.sh sim-unit ClaudeSyncTriggerTests WidgetReloadTests > "$2" 2>&1
echo "EXIT=$?" >> "$2"
kill "${pids[@]}"
