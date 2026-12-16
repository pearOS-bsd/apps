#!/bin/sh
# Builds the launcher applications on macOS: sh build.sh OUTDIR [ours|apple]   (on pearOS / FreeBSD: build-bsd.sh)
set -e
H="$(cd "$(dirname "$0")" && pwd)"
python3 "$H/tools/bundle.py" "${1:?output directory}" "${2:-ours}" sh "$H/tools/cc-mac.sh"
