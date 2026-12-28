#!/bin/sh
set -eu
# pipefail is not available in every POSIX shell, so enable it only if supported
# shellcheck disable=SC3040
(set -o pipefail) 2>/dev/null && set -o pipefail

URL="${1:-http://localhost:8080}"

STATUS="$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "$URL" || true)"
STATUS="${STATUS:-000}"

if [ "$STATUS" = "200" ]; then
    echo "OK: $URL returned HTTP $STATUS"
    exit 0
fi

echo "FAIL: $URL returned HTTP $STATUS (expected 200)" >&2
if [ "$STATUS" = "000" ]; then
    echo "Could not connect. Is the application running and is the URL correct?" >&2
fi
exit 1
