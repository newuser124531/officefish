#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
mime=$(awk -F '\t' 'NR>1 { n=split($7,a,";"); for (i=1;i<=n;i++) if (!seen[a[i]]++) printf "%s;",a[i] }' "$root/packaging/formats.tsv")
if [[ ${1:-} == --check ]]; then
    for key in MimeType Capabilities; do
        [[ $(sed -n "s/^${key}=//p" "$root/packaging/harbour-officefish.desktop") == "$mime" ]]
    done
else
    awk -v mime="$mime" '/^MimeType=/ {$0="MimeType=" mime} /^Capabilities=/ {$0="Capabilities=" mime} {print}' \
        "$root/packaging/harbour-officefish.desktop"
fi
