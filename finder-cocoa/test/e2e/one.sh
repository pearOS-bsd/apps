#!/bin/bash
# one.sh SCENARIO...: run single scenarios without the result bookkeeping of run-all.sh (debug): ./one.sh s04
cd "$(dirname "$0")"; . ./lib.sh; . ./scenarios.sh; mkdir -p "$E2E_OUT"; echo "output: $E2E_OUT"
for f in "$@"; do CHECKS_FAILED=0; CHECKS_TOTAL=0; $f; echo "$f: $CHECKS_FAILED failed of $CHECKS_TOTAL"; done
