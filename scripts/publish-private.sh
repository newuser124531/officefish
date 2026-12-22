#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/project-info.sh"
repo=newuser124531/officefish-dev
owner=${repo%%/*}
email=362872423+newuser124531@users.noreply.github.com

if [[ $(gh api user --jq .login) != "$owner" ]]; then
    printf 'Sign in to GitHub CLI as %s before publishing.\n' "$owner" >&2
    exit 1
fi
if [[ $(gh api "repos/$repo" --jq .private) != true ]]; then
    printf 'Could not verify that %s is private.\n' "$repo" >&2
    exit 1
fi
branch=$(gh api "repos/$repo" --jq .default_branch)

temp=$(mktemp -d "${TMPDIR:-/tmp}/officefish-publish.XXXXXX")
trap 'rm -rf -- "$temp"' EXIT
git_args=(-c credential.helper= -c 'credential.helper=!gh auth git-credential')
git "${git_args[@]}" clone --quiet --single-branch --branch "$branch" "https://github.com/$repo.git" "$temp/source"
cd "$temp/source"

# Replace the managed source tree so removed files also disappear in Git.
git rm -rq --ignore-unmatch -- "${source_paths[@]}" android
for path in "${source_paths[@]}"; do
    cp -R "$project/$path" .
done
git add -- "${source_paths[@]}"
if ! git diff --cached --quiet; then
    TZ=UTC GIT_AUTHOR_NAME="$owner" GIT_AUTHOR_EMAIL="$email" GIT_COMMITTER_NAME="$owner" GIT_COMMITTER_EMAIL="$email" \
        git commit --quiet -m "OfficeFish $version"
    [[ $(gh api "repos/$repo" --jq .private) == true ]]
    git "${git_args[@]}" push origin "HEAD:refs/heads/$branch"
fi
git rev-parse HEAD
