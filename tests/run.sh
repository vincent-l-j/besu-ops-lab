#!/usr/bin/env bash
# Minimal test runner: executes every tests/*_test.sh and fails if any fail.
set -u
cd "$(dirname "$0")"
failed=0
for t in ./*_test.sh; do
  if bash "$t"; then
    echo "PASS $t"
  else
    echo "FAIL $t"
    failed=1
  fi
done
exit "$failed"
