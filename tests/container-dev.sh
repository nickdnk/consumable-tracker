#!/usr/bin/env bash
# Dispatcher inside the dev container. Runs from /work (the mounted addon dir).
set -euo pipefail

cd /work

package() {
    local addon="ConsumableTracker"
    local toc="/work/${addon}.toc"
    [[ -f "${toc}" ]] || { echo "missing ${toc}" >&2; exit 1; }

    local version
    version="$(awk -F': *' '/^## Version:/{print $2; exit}' "${toc}" | tr -d '\r')"
    [[ -n "${version}" ]] || version="dev"

    local dist="/work/dist"
    local staging="${dist}/${addon}"
    rm -rf "${staging}"
    mkdir -p "${staging}"

    cp "${toc}" "${staging}/"
    [[ -f "/work/README.md" ]] && cp "/work/README.md" "${staging}/"
    [[ -f "/work/Bindings.xml" ]] && cp "/work/Bindings.xml" "${staging}/"
    [[ -d "/work/sounds" ]] && cp -R "/work/sounds" "${staging}/"
    [[ -d "/work/Libs" ]] && cp -R "/work/Libs" "${staging}/"
    [[ -d "/work/Fonts" ]] && cp -R "/work/Fonts" "${staging}/"
    [[ -d "/work/Textures" ]] && cp -R "/work/Textures" "${staging}/"

    # Copy addon .lua / .xml files referenced by the .toc (skips comments, blank
    # lines, and Libs/ entries; Libs already copied above as a whole).
    tr -d '\r' < "${toc}" \
        | tr '\\' '/' \
        | grep -vE '^(#|\s*$|Libs/)' \
        | rsync -a --files-from=- /work/ "${staging}/"

    local zip_path="${dist}/${addon}-${version}.zip"
    rm -f "${zip_path}"
    (cd "${dist}" && zip -qr "${zip_path}" "${addon}")
    rm -rf "${staging}"

    echo "packaged: ${zip_path}"
}

case "${1:-}" in
    test)      exec busted --pattern=_spec tests/spec/ ;;
    lint)      exec lua-language-server --check=/work ;;
    fmt)       exec stylua . ;;
    fmt-check) exec stylua --check . ;;
    package)   package ;;
    all)
        stylua --check .
        lua-language-server --check=/work
        busted --pattern=_spec tests/spec/
        package
        ;;
    *)
        echo "usage: dev <test|lint|fmt|fmt-check|package|all>" >&2
        exit 1
        ;;
esac
