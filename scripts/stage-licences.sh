#!/usr/bin/env bash
set -euo pipefail

cache=$1
destination=$2

# Preserve relative paths. For example, several font families have a LICENSE.txt.
copy_notice() {
    local source=$1 path=$2 target=$3 name=${2##*/}
    case "${name,,}" in
        license|license.*|license[-_]*|licence|licence.*|licence[-_]*|licenses.*|\
        *.license|*.licence|copying*|copyright*|notice*|attribution*|3dparty.md|3rdparty.md|ofl.*|patents*)
            install -D -m 0644 "$source/$path" "$target/$path"
            ;;
        *)
            # Core ships additional dependency texts under this directory.
            if [[ "$path" == LICENSES/* ]]; then
                install -D -m 0644 "$source/$path" "$target/$path"
            fi
            ;;
    esac
}

for component in core-source editors-engine sdkjs sdkjs-forms core-fonts document-templates editors-engine/third_party/hunspell; do
    source="$cache/$component"
    target="$destination/${component##*/}"
    git -C "$source" ls-files -z | while IFS= read -r -d '' path; do
        [[ -f "$source/$path" ]] || continue
        copy_notice "$source" "$path" "$target"
    done
done

# Preserve additional notices supplied with the prebuilt core and deployed JS.
for component in core sdk-out/sdkjs; do
    source="$cache/$component"
    target="$destination/${component##*/}-distribution"
    (
        cd "$source"
        find . -type f -print0
    ) | while IFS= read -r -d '' path; do
        copy_notice "$source" "${path#./}" "$target"
    done
done
