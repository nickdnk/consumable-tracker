#!/usr/bin/env bash
# Dev helpers backed by the consumable-tracker-test docker image.
# Usage: ./dev.sh <test|lint|fmt|fmt-check|build|all>

set -euo pipefail

IMAGE=consumable-tracker-test
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Disable MSYS/Cygwin path mangling under git-bash on Windows; on Unix this is a no-op.
export MSYS_NO_PATHCONV=1
export MSYS2_ARG_CONV_EXCL='*'
MOUNT=(-v "${ROOT}:/work")

cmd_build() {
    docker build -t "${IMAGE}" -f "${ROOT}/tests/Dockerfile" "${ROOT}"
}

cmd_test() {
    docker run --rm "${MOUNT[@]}" "${IMAGE}"
}

cmd_lint() {
    docker run --rm "${MOUNT[@]}" --entrypoint lua-language-server "${IMAGE}" --check=/work
}

cmd_fmt() {
    docker run --rm "${MOUNT[@]}" --entrypoint stylua "${IMAGE}" .
}

cmd_fmt_check() {
    docker run --rm "${MOUNT[@]}" --entrypoint stylua "${IMAGE}" --check .
}

cmd_all() {
    cmd_fmt_check && cmd_lint && cmd_test && cmd_package
}

# Package production-only files into dist/ConsumableTracker-<version>.zip.
# Logic lives inside the container at /usr/local/bin/package.
cmd_package() {
    docker run --rm "${MOUNT[@]}" --entrypoint package "${IMAGE}"
}

case "${1:-}" in
    build)     cmd_build ;;
    test)      cmd_test ;;
    lint)      cmd_lint ;;
    fmt)       cmd_fmt ;;
    fmt-check) cmd_fmt_check ;;
    package)   cmd_package ;;
    all)       cmd_all ;;
    *)
        echo "usage: $0 <build|test|lint|fmt|fmt-check|package|all>" >&2
        exit 1
        ;;
esac
