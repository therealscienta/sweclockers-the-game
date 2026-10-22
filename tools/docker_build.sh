#!/usr/bin/env bash
# Builds the web image with the commit and the clean/dirty state of this checkout as its version stamp (the title
# shows "v0.4.0 (1c4c9f5)"). Extra arguments go to `docker compose build`. The Dockerfile has no .git to ask.
# Usage: tools/docker_build.sh [--no-cache] ...   then: docker compose up -d
# WEB_SOURCE=prebuilt tools/docker_build.sh packs build/web instead of exporting (its own stamp is the one inside it).
set -euo pipefail
cd "$(dirname "$0")/.."
export BUILD_COMMIT="${BUILD_COMMIT:-$(git rev-parse --short=7 HEAD 2>/dev/null || echo unknown)}"
if [ -z "${BUILD_DIRTY:-}" ]; then
	BUILD_DIRTY=false
	[ -z "$(git status --porcelain 2>/dev/null)" ] || BUILD_DIRTY=true
fi
export BUILD_DIRTY
exec docker compose build "$@"
