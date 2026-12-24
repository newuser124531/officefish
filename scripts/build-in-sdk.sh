#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/project-info.sh"
cache="$project/.build/vendor"
installed_runtime=/usr/libexec/harbour-officefish/engine

[[ $(uname -m) == aarch64 ]] || { echo "This build requires the ARM64 Sailfish SDK." >&2; exit 1; }
[[ $EUID == 0 ]] || { echo "Run inside the disposable SDK container as root." >&2; exit 1; }
unset GIT_SSL_NO_VERIFY

qt_modules=(sailfishapp Qt5Core Qt5DBus Qt5Gui Qt5Qml Qt5Quick)
qt_packages=()
for module in "${qt_modules[@]}"; do
    qt_packages+=("pkgconfig($module)")
done
zypper --non-interactive install --no-recommends \
    gcc-c++ cmake ninja make rpm-build git ca-certificates curl tar gzip xz unzip \
    pkgconfig binutils libatomic zlib-devel "${qt_packages[@]}"
pkg-config --exists --print-errors "${qt_modules[@]}"
if [[ ${OFFICEFISH_DEBUG_SMOKE:-0} == 1 ]]; then
    zypper --non-interactive install --no-recommends gdb
fi

# Keep RPM work on the container filesystem. The mounted project supplies the
# dependency cache and receives the completed package.
rpm_top=$(mktemp -d /var/tmp/officefish-rpm.XXXXXX)
trap 'rm -rf -- "$rpm_top"' EXIT
mkdir -p "$cache" "$project/out" "$rpm_top"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS}
export GIT_CONFIG_GLOBAL="$cache/gitconfig"
# Fetch only the pinned commit for each component.
checkout() {
    local remote=$1 commit=$2 directory=$3
    mkdir -p "$directory"
    if ! git config --file "$GIT_CONFIG_GLOBAL" --get-all safe.directory | grep -Fxq "$directory"; then
        git config --file "$GIT_CONFIG_GLOBAL" --add safe.directory "$directory"
    fi
    if [[ ! -d "$directory/.git" ]]; then
        git -C "$directory" init -q
    fi
    if [[ $(git -C "$directory" rev-parse HEAD 2>/dev/null || true) != "$commit" ]]; then
        git -C "$directory" fetch --quiet --depth=1 "$remote" "$commit"
        git -C "$directory" checkout --quiet --detach "$commit"
    fi
    [[ $(git -C "$directory" rev-parse HEAD) == "$commit" ]]
    git -C "$directory" diff --quiet HEAD --
}

download() {
    local url=$1 sha=$2 path=$3
    local pending="$path.download"
    if [[ -f "$path" ]] && printf '%s  %s\n' "$sha" "$path" | sha256sum -c -s; then
        return
    fi
    if [[ ! -f "$pending" ]] || ! printf '%s  %s\n' "$sha" "$pending" | sha256sum -c -s; then
        curl --fail --location --retry 3 --connect-timeout 20 "$url" -o "$pending" || return
    fi
    printf '%s  %s\n' "$sha" "$pending" | sha256sum -c || return
    mv -f "$pending" "$path"
}

# The MobileEditors commit ced15ba48c035ce4b5901961e44ac49604989b98 pins these components.
core=19b0e394daeaa21457ccdc5d8ebfaaa91449b725
core_tree=03922a199b8faa5171454ebfe7a40e1784b7741d
engine=10d091199fe1449378a691ac5b6a5ddbd1b4f4a4
sdk=052ea87a23667d98541df4f5ed28e6b016d6fcca
forms=114db448704965637c17a9c381e0e7d062a1187c
fonts=038caeb8d884ad0ef9805afee1074b41f0f630ca
templates=7cb6934e648d6d4dacd12aa260286e030cc0883c
hunspell=8a2fdfe5a6bb1cbafc04b0c8486abcefd17ad903
upstream=https://github.com/Euro-Office
checkout "$upstream/core.git" "$core" "$cache/core-source"
[[ $(git -C "$cache/core-source" rev-parse 'HEAD^{tree}') == "$core_tree" ]]
checkout "$upstream/editors-engine.git" "$engine" "$cache/editors-engine"
hunspell_url=$(git config --file "$cache/editors-engine/.gitmodules" --get submodule.third_party/hunspell.url)
case "$hunspell_url" in https://github.com/*) ;; *) echo "Unexpected Hunspell source" >&2; exit 1 ;; esac
checkout "$hunspell_url" "$hunspell" "$cache/editors-engine/third_party/hunspell"
checkout "$upstream/sdkjs.git" "$sdk" "$cache/sdkjs"
checkout "$upstream/sdkjs-forms.git" "$forms" "$cache/sdkjs-forms"
checkout "$upstream/core-fonts.git" "$fonts" "$cache/core-fonts"
checkout "$upstream/document-templates.git" "$templates" "$cache/document-templates"

download "https://s3.eu-central-4.ionoscloud.com/eo-build-assets/core/main/linux-arm64/desktop/$core_tree.tar.gz" \
    e68aacd94b8f383ef2000ed73b80fa25e0a0602fd54872e507cc241932716adc "$cache/core-arm64.tar.gz"
mkdir -p "$cache/core"
tar -xzf "$cache/core-arm64.tar.gz" -C "$cache/core"
readelf -h "$cache/core/bin/x2t" | grep -q 'AArch64'
ldd "$cache/core/bin/x2t" > "$cache/x2t-ldd.log"
if grep 'not found' "$cache/x2t-ldd.log"; then
    echo "The Euro-Office converter has missing SDK libraries." >&2
    exit 1
fi

# Node builds the architecture-independent editor assets and stays in the build workspace.
node_version=24.24.0
node_dir="$cache/node-v$node_version-linux-arm64"
download "https://nodejs.org/dist/v$node_version/node-v$node_version-linux-arm64.tar.xz" \
    1d72b6c0f94bed300f455af7a57c373b1b899cf6768c51176b336a200db5de31 "$cache/node-arm64.tar.xz"
if [[ ! -x "$node_dir/bin/node" ]]; then
    tar -xJf "$cache/node-arm64.tar.xz" -C "$cache"
fi
export PATH="$node_dir/bin:$PATH"
export npm_config_cache="$cache/npm"
node --version
# Keep the security-reviewed lock separate from the pinned SDK checkout.
npm_build="$rpm_top/sdkjs-build"
sdk_build="$cache/sdkjs/build"
npm_lock="$project/packaging/sdkjs-build-shrinkwrap.json"
mkdir -p "$npm_build"
cp "$sdk_build/package.json" "$npm_build/"
cp "$npm_lock" "$npm_build/npm-shrinkwrap.json"

# npm ci only reports its automatic audit. The explicit audit gates both cold
# builds and reuse of previously compiled editor assets.
audit_report="$project/out/npm-audit.json"
if ! (cd "$npm_build" && npm audit --json --audit-level=low --include=dev --include=optional \
        --registry=https://registry.npmjs.org) > "$audit_report"; then
    printf '%s\n' 'Asset build dependency audit failed. See out/npm-audit.json.' >&2
    exit 1
fi
printf '%s\n' 'Asset build dependency audit passed. See out/npm-audit.json.'

asset_marker="$cache/sdkjs-native.pinned"
asset_signature="$sdk $forms $node_version $(sha256sum "$npm_lock" "$project/scripts/sdk-webpack.cjs" | awk '{print $1}')"
if [[ ! -s "$asset_marker" || $(cat "$asset_marker") != "$asset_signature" ]]; then
    (cd "$npm_build" && npm ci --ignore-scripts --include=dev --include=optional)
    # This directory is generated by npm in the SDK cache.
    rm -rf -- "$sdk_build/node_modules"
    mv "$npm_build/node_modules" "$sdk_build/node_modules"
    (
        staging=$(mktemp -d "$cache/sdk-out.XXXXXX")
        trap 'rm -rf -- "$staging"' EXIT
        cd "$sdk_build"
        export BUILD_ROOT="$staging" SDK_ADDONS="$cache/sdkjs-forms"
        export GOMAXPROCS=2
        node scripts/deploy-assets.cjs
        # OfficeFish installs these three editors. Compile each chunk in its own process.
        for editor in word cell slide; do
            for chunk in min all; do
                printf '\nCompiling Euro-Office %s:%s\n' "$editor" "$chunk"
                ./node_modules/.bin/webpack --config "$project/scripts/sdk-webpack.cjs" \
                    --env bundle="$editor:$chunk"
            done
            test -s "$staging/sdkjs/$editor/sdk-all-min.js"
            test -s "$staging/sdkjs/$editor/sdk-all.js"
        done
        rm -rf -- "$cache/sdk-out"
        mv -- "$staging" "$cache/sdk-out"
    )
    printf '%s\n' "$asset_signature" > "$asset_marker"
fi

# The generated font index records absolute font paths. Make these the installed
# RPM paths, using the disposable build container as the staging environment.
mkdir -p "$installed_runtime"/{empty,fonts,bundled-fonts,sdkjs}
cp -a "$cache/core/bin/"*.so* "$cache/core/bin/cmap.bin" "$cache/core/bin/x2t" "$installed_runtime/"
tar -C "$cache/core-fonts" --exclude=.git --exclude=.github --exclude=ASC.ttf -cf - . |
    tar -x -C "$installed_runtime/bundled-fonts"
install -m 0644 "$project/packaging/templates/blank.docx" "$installed_runtime/empty/new.docx"
deployment="$cache/sdk-out/sdkjs"
for editor in word cell slide; do
    mkdir -p "$installed_runtime/sdkjs/$editor"
    cp "$deployment/$editor/sdk-all-min.js" "$deployment/$editor/sdk-all.js" "$installed_runtime/sdkjs/$editor/"
done
cp -a "$deployment/slide/themes" "$installed_runtime/sdkjs/slide/"
mkdir -p "$installed_runtime/sdkjs"/{common/Native,common/libfont/engine,common/SmartArts,common/Charts,pdf/src/engine}
cp "$deployment/common/Native/"*.js "$installed_runtime/sdkjs/common/Native/"
cp "$deployment/common/libfont/engine/fonts_native.js" "$installed_runtime/sdkjs/common/libfont/engine/"
cp "$deployment/pdf/src/engine/drawingfile_native.js" "$installed_runtime/sdkjs/pdf/src/engine/"
cp -a "$cache/sdkjs/common/SmartArts/SmartArtDrawing" "$cache/sdkjs/common/SmartArts/SmartArtData" "$installed_runtime/sdkjs/common/SmartArts/"
"$node_dir/bin/node" "$project/scripts/stage-smartart.cjs" "$cache/sdkjs/common/SmartArts" "$installed_runtime/smartart-layouts.json"
cp "$cache/sdkjs/common/Charts/ChartStyles.js" "$installed_runtime/sdkjs/common/Charts/"
cp "$cache/sdkjs/3DPARTY.md" "$installed_runtime/sdkjs/"
# The upstream archive keeps the font generator in tools/ and its shared libraries in bin/.
LD_LIBRARY_PATH="$cache/core/bin" \
    "$cache/core/tools/allfontsgen" --use-system=false --input="$installed_runtime/bundled-fonts" \
    --allfonts="$installed_runtime/fonts/AllFonts.js" --selection="$installed_runtime/fonts/font_selection.bin"
cat > "$installed_runtime/DoctRenderer.config" <<'XML'
<Settings>
<file>./sdkjs/common/Native/native.js</file>
<file>./sdkjs/vendor/xregexp-all-min.js</file>
<allfonts>./fonts/AllFonts.js</allfonts>
<sdkjs>./sdkjs</sdkjs>
</Settings>
XML
# The app's host build normally obtains xregexp from sdkjs or the deployed assets.
mkdir -p "$installed_runtime/sdkjs/vendor"
for candidate in "$deployment/vendor/xregexp-all-min.js" "$cache/sdkjs/vendor/xregexp-all-min.js"; do
    if [[ -s "$candidate" ]]; then
        cp "$candidate" "$installed_runtime/sdkjs/vendor/"
        break
    fi
done
# New sdkjs bundles include xregexp themselves. Keep the loader config valid if it is no longer separate.
if [[ ! -s "$installed_runtime/sdkjs/vendor/xregexp-all-min.js" ]]; then
    sed -i '\|./sdkjs/vendor/xregexp-all-min.js|d' "$installed_runtime/DoctRenderer.config"
fi
test -s "$installed_runtime/fonts/font_selection.bin"
LD_LIBRARY_PATH="$installed_runtime" \
    "$node_dir/bin/node" "$project/scripts/stage-slide-designs.cjs" "$installed_runtime"

licence_stage="$rpm_top/licences"
mkdir -p "$licence_stage"
bash "$project/scripts/stage-licences.sh" "$cache" "$licence_stage"
cp -R "$project/packaging/notices/." "$licence_stage/"
cp "$project/LICENSE" "$project/UPSTREAM.md" "$licence_stage/"
(
    cd "$installed_runtime"
    find . \( -type f -o -type l \) -print | LC_ALL=C sort
) > "$licence_stage/engine-runtime-files.txt"
# Keep the verified dependency checkout untouched by the local engine patch.
engine_source="$rpm_top/editors-engine"
mkdir -p "$engine_source"
tar -C "$cache/editors-engine" --exclude=.git -cf - . | tar -C "$engine_source" -xf -
git -C "$engine_source" apply "$project/packaging/patches/protected-documents.patch" \
    "$project/packaging/patches/editor-controls.patch" "$project/packaging/patches/pdf-controls.patch"
git -C "$engine_source" apply "$project/packaging/patches/converter-process.patch" "$project/packaging/patches/pdf-page-layout.patch"
git -C "$engine_source" apply "$project/packaging/patches/offline-tools.patch" "$project/packaging/patches/editor-interactions.patch"
git -C "$engine_source" apply "$project/packaging/patches/pdf-direct-editing.patch"
git -C "$engine_source" apply "$project/packaging/patches/selection-editing.patch"
git -C "$engine_source" apply "$project/packaging/patches/drawing-tracks.patch"
cp "$project/packaging/harbour-officefish.spec" "$rpm_top/SPECS/"
# Use the same source layout for a release ZIP or a Git checkout.
tar -czf "$rpm_top/SOURCES/OfficeFish-$version.tar.gz" -C "$project" \
    --sort=name --mtime=@946684800 --owner=0 --group=0 --numeric-owner --exclude=.DS_Store --exclude=.git \
    --transform="flags=rh;s,^,OfficeFish-$version/," "${source_paths[@]}"
OFFICEFISH_FIDELITY_OUTPUT="$project/out/office-fidelity-$version-$release.tar.gz" \
    rpmbuild -bb --target=aarch64 \
        --define "_topdir $rpm_top" \
        --define "_buildhost officefish-build" \
        --define "_officefish_licences $licence_stage" \
        --define "_officefish_vendor $cache" \
        --define "_officefish_runtime $installed_runtime" \
        --define "_officefish_engine_source $engine_source" \
        --define "_officefish_node $node_dir/bin/node" \
        "$rpm_top/SPECS/harbour-officefish.spec"
# Validate the actual build outputs before publishing them from the host.
package="$rpm_top/RPMS/aarch64/$rpm"
archive="$rpm_top/SOURCES/OfficeFish-$version.tar.gz"
tar -tzf "$archive" > "$rpm_top/source-files.txt"
rpm -qpl "$package" > "$rpm_top/payload-files.txt"
rpm -qp --qf '%{NAME}\n%{VERSION}\n%{RELEASE}\n%{ARCH}\n%{BUILDHOST}\n%{URL}\n' \
    "$package" > "$rpm_top/rpm-header.txt"
"$node_dir/bin/node" "$project/scripts/check-release.cjs" "$project" \
    "$rpm_top/source-files.txt" "$rpm_top/payload-files.txt" "$rpm_top/rpm-header.txt" \
    "$version" "$release" | tee "$project/out/release-scan.txt"

install -m 0644 "$rpm_top/RPMS/aarch64/$rpm" \
    "$project/out/$rpm"
install -m 0644 "$rpm_top/SOURCES/OfficeFish-$version.tar.gz" "$project/out/$source_archive"
rpm -qp --qf '%{NAME} %{VERSION}-%{RELEASE} %{ARCH}\n' "$project/out/$rpm"
