#!/usr/bin/env bash
# Tracer-bullet test: proves the test runner and CI are wired up.
set -eu
cd "$(dirname "$0")/.."
test -f ROADMAP.md
