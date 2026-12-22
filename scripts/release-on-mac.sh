#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/project-info.sh"
repo=newuser124531/officefish-dev
tag="v$version"
package="$project/out/$rpm"
source_package="$project/out/$source_archive"

fail() { printf '%s\n' "$1" >&2; exit 1; }
[[ $(gh api user --jq .login) == newuser124531 ]] || fail "Sign in to GitHub CLI as newuser124531."
[[ $(gh api "repos/$repo" --jq .private) == true ]] || fail "Could not verify that $repo is private."
if gh release view "$tag" --repo "$repo" --json url --jq .url 2>/dev/null; then
    fail "Release $tag is already published."
fi

bash "$project/scripts/build-on-mac.sh"
[[ -s "$package" ]] || fail "RPM missing: $package"
[[ -s "$source_package" ]] || fail "Source archive missing: $source_package"

# Publish the exact sources that rpmbuild used, even if the checkout changed.
work=$(mktemp -d "$project/out/.release.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
tar -xzf "$source_package" -C "$work"
commit=$(bash "$work/OfficeFish-$version/scripts/publish-private.sh")
[[ $(gh api "repos/$repo/commits/$commit" --jq .sha) == "$commit" ]] || fail "The source commit is missing from GitHub."

existing=$(gh api "repos/$repo/git/matching-refs/tags/$tag" --jq ".[] | select(.ref == \"refs/tags/$tag\") | .ref")
if [[ -n "$existing" ]]; then
    [[ $(gh api "repos/$repo/commits/$tag" --jq .sha) == "$commit" ]] || fail "$tag points to a different commit."
fi

(cd "$project/out" && shasum -a 256 "$rpm" "$source_archive") > "$work/SHA256SUMS"
cat > "$work/notes.md" <<EOF
Private test release. Updates the pinned Euro-Office JavaScript build
dependencies and requires a clean npm audit before building or reusing
editor assets.

The attached \`$source_archive\` contains the exact OfficeFish source and build scripts
used for this RPM. [Upstream sources and licences](https://github.com/$repo/blob/$commit/UPSTREAM.md)
lists the matching dependency revisions and build inputs. SHA256SUMS covers the
RPM and the source archive.
EOF
[[ $(gh api "repos/$repo" --jq .private) == true ]] || fail "Could not verify that $repo is private."
gh release create "$tag" "$package" "$source_package" "$work/SHA256SUMS" \
    --repo "$repo" --target "$commit" --title "OfficeFish $version" \
    --prerelease --notes-file "$work/notes.md"
