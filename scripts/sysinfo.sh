#!/bin/sh
set -eu
# pipefail is not available in every POSIX shell, so enable it only if supported
# shellcheck disable=SC3040
(set -o pipefail) 2>/dev/null && set -o pipefail

echo "User: $(whoami) (effective UID: $(id -u))"
echo "Hostname: $(hostname)"
echo "Kernel release: $(uname -r)"
echo "Date (ISO-8601): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "Disk usage:"
df -h /
echo "Memory usage:"
free -h

if docker info >/dev/null 2>&1; then
    echo "Docker daemon: running"
else
    echo "Docker daemon: not running"
fi

