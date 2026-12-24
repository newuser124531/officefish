#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/project-info.sh"
image=${OFFICEFISH_SDK_IMAGE:-sha256:3238a8434d0c678a3865ea38f2e55c78cca1d86e8deb9a07c0603cb314787008}
container_project="/work/OfficeFish-$version"
mounts=(--mount "type=bind,src=$project,dst=$container_project")

mkdir -p "$project/out" "$project/.build"
if [[ ! -d "$project/.build/vendor" ]]; then
    for prior_version in "$version" 0.2.19 0.2.18 0.2.17 0.2.16-2 0.2.16 0.2.15 0.2.14 0.2.13 0.2.12 0.2.11 0.2.10 0.2.9-2 0.2.9 0.2.8 0.2.7 0.2.6 0.2.5-reading-controls 0.2.5 0.2.4-4 0.2.4-3 0.2.4-2 0.2.4 0.2.3 0.2.2 0.2.1 0.2.0 0.1.9 0.1.8 0.1.7 0.1.6 0.1.5 0.1.4 0.1.3 0.1.2 0.1.1 0.1.0; do
        previous_cache="$HOME/Developer/OfficeFish-$prior_version/.build"
        if [[ "$previous_cache" != "$project/.build" && -d "$previous_cache/vendor" ]]; then
            mounts+=(--mount "type=bind,src=$previous_cache,dst=$container_project/.build")
            break
        fi
    done
fi

docker image inspect "$image" >/dev/null
docker run --rm --pull=never --platform linux/arm64 --user 0 --env OFFICEFISH_DEBUG_SMOKE \
    "${mounts[@]}" --workdir "$container_project" --entrypoint /bin/bash \
    "$image" scripts/build-in-sdk.sh 2>&1 | tee "$project/out/build.log"
