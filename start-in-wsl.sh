#!/bin/bash
# Bloodboard auto-starts with WSL via the user systemd unit `bloodboard.service`.
# This script just waits for it (starting the unit if needed) and reports failure.
set -u

for _ in $(seq 1 80); do
    if curl -fsS -o /dev/null http://127.0.0.1:8787/ 2>/dev/null; then
        exit 0
    fi
    sleep 0.1
done

systemctl --user start bloodboard.service 2>/dev/null || true

for _ in $(seq 1 120); do
    if curl -fsS -o /dev/null http://127.0.0.1:8787/ 2>/dev/null; then
        exit 0
    fi
    sleep 0.1
done

echo "Bloodboard did not start:" >&2
tail -n 20 "$HOME/bloodboard/server.log" >&2
exit 1
