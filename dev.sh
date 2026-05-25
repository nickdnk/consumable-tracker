#!/usr/bin/env bash
# Forwards args to the dispatcher inside the consumable-tracker-test container.
# Usage: ./dev.sh <build|test|lint|fmt|fmt-check|package|all>
set -euo pipefail

IMAGE=consumable-tracker-test
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" == "build" ]]; then
    exec docker build -t "${IMAGE}" -f "${ROOT}/tests/Dockerfile" "${ROOT}"
fi

# `//work` suppresses git-bash MSYS path conversion on Windows; no-op elsewhere.
exec docker run --rm -v "${ROOT}://work" "${IMAGE}" "$@"
