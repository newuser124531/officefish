#!/usr/bin/env bash
set -euo pipefail

runtime=$1
licences=$2

for path in LICENSE UPSTREAM.md engine-runtime-files.txt \
    core-source/LICENSE.txt core-source/3DPARTY.md core-source/LICENSES/AGPL-3.0-only.txt \
    core-source/Common/license/header.license core-source/PdfFile/Resources/CMap/CMap/LICENSE.md \
    v8/LICENSE icu/LICENSE core-hunspell/COPYING.MPL hunspell/COPYING.MPL \
    editors-engine/LICENSE sdkjs/LICENSE.txt sdkjs-forms/LICENSE.txt \
    core-fonts/noto/LICENSE.txt core-fonts/ubuntu-font-family/LICENSE.txt \
    document-templates/LICENSE tree-sitter/LICENSE tree-sitter/LICENSE-Unicode \
    tree-sitter-python/LICENSE tree-sitter-javascript/LICENSE tree-sitter-typescript/LICENSE \
    tomlplusplus/LICENSE libyaml/License md4c/LICENSE.md; do
    if [[ ! -s "$licences/$path" ]]; then
        printf 'Missing package notice: %s\n' "$path" >&2
        exit 1
    fi
done

if [[ -n $(find "$runtime" -iname ASC.ttf -print -quit) ]] ||
        grep -qiE 'ASC\.ttf|ASCW3' "$runtime/fonts/AllFonts.js"; then
    printf '%s\n' 'The excluded ASC font is still present in the RPM runtime.' >&2
    exit 1
fi
