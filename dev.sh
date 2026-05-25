#!/usr/bin/env bash
# Dev helpers backed by the consumable-tracker-test docker image.
# Usage: ./dev.sh <test|lint|fmt|fmt-check|build|all>

set -euo pipefail

IMAGE=consumable-tracker-test
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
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
cmd_package() {
    local addon="ConsumableTracker"
    local toc="${ROOT}/${addon}.toc"
    [[ -f "${toc}" ]] || { echo "missing ${toc}" >&2; exit 1; }

    local version
    version="$(awk -F': *' '/^## Version:/{print $2; exit}' "${toc}" | tr -d '\r')"
    [[ -n "${version}" ]] || version="dev"

    local dist="${ROOT}/dist"
    local staging="${dist}/${addon}"
    rm -rf "${staging}"
    mkdir -p "${staging}"

    cp "${toc}" "${staging}/"
    [[ -f "${ROOT}/README.md" ]] && cp "${ROOT}/README.md" "${staging}/"
    [[ -f "${ROOT}/Bindings.xml" ]] && cp "${ROOT}/Bindings.xml" "${staging}/"
    [[ -d "${ROOT}/sounds" ]] && cp -R "${ROOT}/sounds" "${staging}/"
    [[ -d "${ROOT}/Libs" ]] && cp -R "${ROOT}/Libs" "${staging}/"
    [[ -d "${ROOT}/Fonts" ]] && cp -R "${ROOT}/Fonts" "${staging}/"

    # Copy addon .lua / .xml files referenced by the .toc (skips comments, blank
    # lines, and Libs/ entries; Libs already copied above as a whole).
    tr -d '\r' < "${toc}" \
        | tr '\\' '/' \
        | grep -vE '^(#|\s*$|Libs/)' \
        | rsync -a --files-from=- "${ROOT}/" "${staging}/"

    local zip_path="${dist}/${addon}-${version}.zip"
    rm -f "${zip_path}"
    (cd "${dist}" && zip -qr "${zip_path}" "${addon}")
    rm -rf "${staging}"

    echo "packaged: ${zip_path}"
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
