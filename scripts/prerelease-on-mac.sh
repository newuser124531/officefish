#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/project-info.sh"
repo=newuser124531/officefish
owner=${repo%%/*}
email=362872423+newuser124531@users.noreply.github.com
base=f2ed477e494329893f64ad1d09d6a11d057d92fe
tag="v$version"
package="$project/out/$rpm"
source_package="$project/out/$source_archive"

fail() { printf '%s\n' "$1" >&2; exit 1; }
[[ $# == 0 || ($# == 1 && $1 == --reuse-build) ]] || fail "Usage: $0 [--reuse-build]"
[[ $(gh api user --jq .login) == "$owner" ]] || fail "Sign in to GitHub CLI as $owner."
[[ $(gh api "repos/$repo" --jq .visibility) == public ]] || fail "Could not verify the public release repository."
branch=$(gh api "repos/$repo" --jq .default_branch)
[[ -n "$branch" ]] || fail "Could not find the default branch."

# Resolve any pre-existing tag through Git, where an absent ref is distinct
# from a transport or authentication failure.
mkdir -p "$project/out"
work=$(mktemp -d "$project/out/.prerelease.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
gitcmd=(git -c credential.helper= -c 'credential.helper=!gh auth git-credential')
remote="https://github.com/$repo.git"
"${gitcmd[@]}" clone --quiet --single-branch --branch "$branch" "$remote" "$work/git"
git -C "$work/git" cat-file -e "$base^{commit}" || fail "The recorded source base is missing."
git -C "$work/git" merge-base --is-ancestor "$base" HEAD || fail "The default branch diverged from the recorded source base."

repo_checkout="$work/git"
git -C "$repo_checkout" rm -rq --ignore-unmatch -- "${source_paths[@]}"
COPYFILE_DISABLE=1 tar -cf - --exclude=.DS_Store --exclude=.git -C "$project" "${source_paths[@]}" |
    COPYFILE_DISABLE=1 tar -xf - -C "$repo_checkout"
git -C "$repo_checkout" add -- "${source_paths[@]}"
git -C "$repo_checkout" diff --cached --check -- . ':(exclude)third_party'
# Allow a retry when the default branch already contains the same source.
if ! git -C "$repo_checkout" diff --quiet "$base" HEAD -- "${source_paths[@]}" &&
        ! git -C "$repo_checkout" diff --cached --quiet HEAD -- "${source_paths[@]}"; then
    fail "App source on the default branch changed after this ZIP was prepared."
fi

if [[ $# == 0 ]]; then
    bash "$project/scripts/build-on-mac.sh"
else
    grep -Fxq "harbour-officefish $version-$release aarch64" "$project/out/build.log" ||
        fail "The build log does not confirm the requested RPM."
    grep -Eq '^Verified [0-9]+ source files, RPM metadata and [0-9]+ payload paths\.$' "$project/out/release-scan.txt" ||
        fail "The package privacy scan did not complete."
fi
[[ -s "$package" && -s "$source_package" && -s "$project/out/release-scan.txt" ]] ||
    fail "The build did not produce the RPM, source and verification report."
tar -xzf "$source_package" -C "$work"
compiled="$work/OfficeFish-$version"
for path in "${source_paths[@]}"; do
    diff -qr -x .DS_Store -x .git "$compiled/$path" "$repo_checkout/$path" ||
        fail "The built sources differ from the staged release sources."
done

if "${gitcmd[@]}" ls-remote --exit-code --tags "$remote" "refs/tags/$tag" > "$work/tag"; then
    "${gitcmd[@]}" -C "$repo_checkout" fetch --quiet origin "refs/tags/$tag:refs/tags/$tag"
    commit=$(git -C "$repo_checkout" rev-parse "$tag^{commit}")
    git -C "$repo_checkout" diff --cached --quiet "$commit" -- "${source_paths[@]}" ||
        fail "$tag points to different build sources."
    git -C "$repo_checkout" merge-base --is-ancestor "$commit" HEAD ||
        fail "$tag exists outside the default branch. Review the remote refs before publishing."
else
    status=$?
    [[ $status == 2 ]] || fail "Could not check the remote release tag."
    if ! git -C "$repo_checkout" diff --cached --quiet; then
        TZ=UTC GIT_AUTHOR_NAME="$owner" GIT_AUTHOR_EMAIL="$email" GIT_COMMITTER_NAME="$owner" GIT_COMMITTER_EMAIL="$email" \
            git -C "$repo_checkout" -c core.hooksPath=/dev/null commit --quiet -m "OfficeFish $version prerelease"
    fi
    commit=$(git -C "$repo_checkout" rev-parse HEAD)
    [[ $(gh api "repos/$repo" --jq .visibility) == public ]] || fail "Repository visibility changed."
    "${gitcmd[@]}" -C "$repo_checkout" push --atomic origin "$commit:refs/heads/$branch" "$commit:refs/tags/$tag"
fi

(cd "$project/out" && shasum -a 256 "$rpm" "$source_archive") > "$work/SHA256SUMS"
cat > "$work/notes.md" <<NOTES
Native Sailfish OS ARM64 test release (RPM release $release).
Adds slide tables, symbols, visual layout previews, a slide filmstrip,
background and theme-colour controls, and timed transitions.
Adds spreadsheet sort, filters, validation, named ranges, structured
tables, conditional formatting presets and basic pivot tables.
Extends chart and drawing tools in spreadsheets and presentations.

[Version history](https://github.com/$repo/blob/$tag/CHANGELOG.md) and the
[feature tracker](https://github.com/$repo/blob/$tag/docs/OfficeFish-Feature-Tracker.md)
record remaining work and device checks.

The attached source is the snapshot used for the RPM. SHA256SUMS covers
both downloads. [Upstream sources and licences](https://github.com/$repo/blob/$tag/UPSTREAM.md)
lists the bundled dependencies. The release is for testing on the Jolla.
NOTES

if gh release view "$tag" --repo "$repo" --json isDraft --jq '.isDraft' > "$work/existing" 2>/dev/null; then
    [[ $(cat "$work/existing") == false ]] || fail "A draft already exists for $tag. Inspect the draft before publishing."
    printf 'Checking the existing %s release and its assets.\n' "$tag"
else
    [[ $(gh api "repos/$repo" --jq .visibility) == public ]] || fail "Repository visibility changed."
    gh release create "$tag" "$package" "$source_package" "$work/SHA256SUMS" \
        --repo "$repo" --verify-tag --title "OfficeFish $version" --prerelease --latest=false --notes-file "$work/notes.md"
fi

# Check the tag API after propagation, then verify the exact bytes users install.
verified=false
for delay in 1 2 4 8 16; do
    if gh api "repos/$repo/releases/tags/$tag" \
            --jq '[.tag_name, .draft, .prerelease, ([.assets[] | select(.state == "uploaded") | .name] | sort)]' \
            > "$work/release.json" 2>/dev/null &&
        [[ $(cat "$work/release.json") == "[\"$tag\",false,true,[\"$source_archive\",\"SHA256SUMS\",\"$rpm\"]]" ]]; then
        verified=true
        break
    fi
    sleep "$delay"
done
[[ "$verified" == true ]] || fail "GitHub has not confirmed the prerelease and all three assets."
mkdir "$work/downloads"
gh release download "$tag" --repo "$repo" --dir "$work/downloads" \
    --pattern "$rpm" --pattern "$source_archive" --pattern 'SHA256SUMS'
cmp "$work/SHA256SUMS" "$work/downloads/SHA256SUMS"
(cd "$work/downloads" && shasum -a 256 -c SHA256SUMS)
[[ $(gh api "repos/$repo/commits/$tag" --jq .sha) == "$commit" ]] || fail "Release tag verification failed."
{
    printf 'Verified prerelease: https://github.com/%s/releases/tag/%s\n' "$repo" "$tag"
    printf 'Source commit: %s\n' "$commit"
    cat "$work/SHA256SUMS"
} | tee "$project/out/prerelease-verification.txt"
