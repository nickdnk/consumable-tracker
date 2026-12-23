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

CMD="${1:-}"
docker run --rm -v "/${ROOT}://work" "${IMAGE}" "$@"

# TEMPORARY: after `package` (or `all`, which runs package last), drop the freshly-built zip into
# the local WoW Forever AddOns folder so the next /reload picks it up. Remove this block once the
# workflow no longer needs the auto-install.
if [[ "${CMD}" == "package" || "${CMD}" == "all" ]]; then
    GAME_DIR="/Applications/World of Warcraft/_forever_"
    ADDONS_DIR="${GAME_DIR}/Interface/AddOns"
    ZIP="$(ls -t "${ROOT}/dist"/ConsumableTracker-*.zip 2>/dev/null | head -1)"
    if [[ -n "${ZIP}" && -d "${GAME_DIR}" ]]; then
        mkdir -p "${ADDONS_DIR}"
        rm -rf "${ADDONS_DIR}/ConsumableTracker"
        unzip -q -o "${ZIP}" -d "${ADDONS_DIR}"
        echo "installed: ${ADDONS_DIR}/ConsumableTracker"
    elif [[ ! -d "${GAME_DIR}" ]]; then
        echo "skip install: ${GAME_DIR} not found"
    fi
fi
