#!/bin/bash
# record.sh [seconds]: record every booted Pulse simulator's real screen at the same time.
set -u
SECS=${1:-8}; PIDS=()
for f in rec/*.udid; do
  TAG=$(basename "$f" .udid); ID=$(cat "$f")
  xcrun simctl launch "$ID" sh.instabox.demo.pulse >/dev/null 2>&1 || true
done
sleep 1
for f in rec/*.udid; do
  TAG=$(basename "$f" .udid); ID=$(cat "$f")
  xcrun simctl io "$ID" recordVideo --codec=h264 --force "rec/$TAG.mp4" 2> "rec/$TAG.reclog" & PIDS+=($!)
done
date +%s.%N > rec/start.t 2>/dev/null || date +%s > rec/start.t
sleep "$SECS"
for p in "${PIDS[@]}"; do kill -INT "$p"; done
for p in "${PIDS[@]}"; do wait "$p" || true; done
ls -la rec/*.mp4
