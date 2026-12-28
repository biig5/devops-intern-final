#!/bin/sh
set -eu
# pipefail is not available in every POSIX shell, so enable it only if supported
# shellcheck disable=SC3040
(set -o pipefail) 2>/dev/null && set -o pipefail

echo "User: $(whoami) (effective UID: $(id -u))"

if docker info >/dev/null 2>&1; then
    echo "Docker daemon: running"
else
    echo "Docker daemon: not running"
fi

