#!/usr/bin/env bash
# Sends a steady stream of requests to the service and prints one line per
# second: how many succeeded and how many failed. Stop it with Ctrl-C.
#
#   scripts/traffic.sh <url> [requests per second]
#
# The SLO alerts ignore windows with fewer than 20 requests, so an idle
# service never alerts. Run this during a game day.
set -euo pipefail

url=${1:?usage: traffic.sh <url> [rps]}
rps=${2:-5}
gap=$(awk "BEGIN { print 1 / $rps }")

while true; do
  # Start one request every 1/rps seconds without waiting for the previous one,
  # so a slow service doesn't lower the rate. Each prints its status code.
  codes=$(
    for _ in $(seq "$rps"); do
      curl -s -o /dev/null -w '%{http_code}\n' --max-time 5 "$url/" &
      sleep "$gap"
    done
    wait
  )
  ok=$(grep -c '^2' <<<"$codes" || true)
  printf '%s ok=%d fail=%d\n' "$(date -u +%H:%M:%S)" "$ok" "$((rps - ok))"
done
