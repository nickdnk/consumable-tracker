#!/usr/bin/env bash
# Package the addon for distribution. Runs inside the dev container.
# Expects the addon source to be mounted at /work.

set -euo pipefail

ADDON="ConsumableTracker"
ROOT="/work"
TOC="${ROOT}/${ADDON}.toc"
[[ -f "${TOC}" ]] || { echo "missing ${TOC}" >&2; exit 1; }

VERSION="$(awk -F': *' '/^## Version:/{print $2; exit}' "${TOC}" | tr -d '\r')"
[[ -n "${VERSION}" ]] || VERSION="dev"

DIST="${ROOT}/dist"
STAGING="${DIST}/${ADDON}"
rm -rf "${STAGING}"
mkdir -p "${STAGING}"

cp "${TOC}" "${STAGING}/"
[[ -f "${ROOT}/README.md" ]] && cp "${ROOT}/README.md" "${STAGING}/"
[[ -f "${ROOT}/Bindings.xml" ]] && cp "${ROOT}/Bindings.xml" "${STAGING}/"
[[ -d "${ROOT}/sounds" ]] && cp -R "${ROOT}/sounds" "${STAGING}/"
[[ -d "${ROOT}/Libs" ]] && cp -R "${ROOT}/Libs" "${STAGING}/"
[[ -d "${ROOT}/Fonts" ]] && cp -R "${ROOT}/Fonts" "${STAGING}/"

# Copy addon .lua / .xml files referenced by the .toc (skips comments, blank
# lines, and Libs/ entries; Libs already copied above as a whole).
tr -d '\r' < "${TOC}" \
    | tr '\\' '/' \
    | grep -vE '^(#|\s*$|Libs/)' \
    | rsync -a --files-from=- "${ROOT}/" "${STAGING}/"

ZIP="${DIST}/${ADDON}-${VERSION}.zip"
rm -f "${ZIP}"
(cd "${DIST}" && zip -qr "${ZIP}" "${ADDON}")
rm -rf "${STAGING}"

echo "packaged: ${ZIP}"
