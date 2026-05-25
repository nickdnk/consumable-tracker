#!/usr/bin/env bash
# Forwards args to the dispatcher inside the consumable-tracker-test container.
# Usage: ./dev.sh <build|test|lint|fmt|fmt-check|package|all>
set -euo pipefail

IMAGE=consumable-tracker-test
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" == "build" ]]; then
    exec docker build -t "${IMAGE}" -f "${ROOT}/tests/Dockerfile" "${ROOT}"
fi

# Suppress git-bash MSYS path conversion under Windows (no-op elsewhere).
# Both the leading `/` on the source side and `//` on the target side are needed.
export MSYS_NO_PATHCONV=1
exec docker run --rm -v "/${ROOT}://work" "${IMAGE}" "$@"
