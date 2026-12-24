#!/usr/bin/env bash
# A program that cannot start again, then can; run by run.sh.
set -euo pipefail

for program in supla-server supla-scheduler; do
    dc exec -T supla-server chmod a-x "/usr/local/bin/$program"
    # The image has no pkill; comm holds the whole of both names.
    dc exec -T supla-server bash -c '
        for comm in /proc/[0-9]*/comm; do
            if grep -qsx "$1" "$comm"; then pid=${comm%/comm}; kill -KILL "${pid#/proc/}"; fi
        done' bash "$program"
    wait_health unhealthy 30 supla-server
    # Longer than the few tries of the image's own supervisord file.
    sleep 10
    dc exec -T supla-server chmod a+x "/usr/local/bin/$program"
    # supervisord waits longer before each try.
    wait_health healthy 60 supla-server
done
