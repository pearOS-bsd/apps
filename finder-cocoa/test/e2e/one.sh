#!/bin/bash
# one.sh SCENARIO...: run single scenarios without the result bookkeeping of run-all.sh (debug): ./one.sh s04
# Takes /tmp/glvm.lock itself (shared with run-all.sh and the other agents that use the VM): do not wrap it in flock.  E2E_LOCKED=1 skips the lock.
cd "$(dirname "$0")"
if [ -z "$E2E_LOCKED" ]; then E2E_LOCKED=1 exec flock -w 3000 /tmp/glvm.lock "$0" "$@"; fi
. ./lib.sh; . ./scenarios.sh; mkdir -p "$E2E_OUT"; echo "output: $E2E_OUT"
for f in "$@"; do CHECKS_FAILED=0; CHECKS_TOTAL=0; $f; echo "$f: $CHECKS_FAILED failed of $CHECKS_TOTAL"; done
