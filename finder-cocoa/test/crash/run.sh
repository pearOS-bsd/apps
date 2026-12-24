#!/bin/sh
# sh run.sh : build FCCrash.m as C with the test and run it (Linux or macOS)
set -e
H="$(cd "$(dirname "$0")" && pwd)"; T="$(mktemp -d)"
case "$(uname)" in Linux) L=-ldl ;; *) L= ;; esac
${CC:-cc} -Wall -O1 -I"$H/../.." -x c "$H/../../FCCrash.m" "$H/crashtest.c" -o "$T/crashtest" $L
cd "$T"; ./crashtest; r=$?
rm -f "$T/crashtest"; rmdir "$T"; exit $r
