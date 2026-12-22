#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/project-info.sh"
if [[ $# != 1 || ! "$1" =~ ^defaultuser@[[:alnum:]][[:alnum:].:-]*$ ]]; then
    printf 'Usage: %s defaultuser@<jolla-host>\n' "$0" >&2
    exit 2
fi
phone=$1
file="$project/out/$rpm"
if [[ ! -s "$file" ]]; then
    printf 'Build the ARM64 RPM first. Expected %s\n' "$file" >&2
    exit 1
fi
checksum=$(shasum -a 256 "$file" | awk '{print $1}')
connection=$(mktemp -d "${TMPDIR:-/tmp}/officefish.XXXXXX")
socket="$connection/ssh"
ssh_options=(-o ConnectTimeout=10 -o ServerAliveInterval=15 -o "ControlPath=$socket")
remote_tmp=
cleanup() {
    if [[ -n "$remote_tmp" ]]; then
        ssh -T -o BatchMode=yes "${ssh_options[@]}" "$phone" "rm -f -- '$remote_tmp'" >/dev/null 2>&1 || :
    fi
    ssh -O exit "${ssh_options[@]}" "$phone" >/dev/null 2>&1 || :
    rmdir "$connection" 2>/dev/null || :
}
trap cleanup EXIT

printf 'Connecting to %s\n' "$phone"
remote_tmp=$(ssh -T -o ControlMaster=auto -o ControlPersist=90 "${ssh_options[@]}" "$phone" '
    set -eu
    umask 077
    mkdir -p /home/defaultuser/Downloads
    mktemp /home/defaultuser/Downloads/.officefish.XXXXXX
')
if [[ ! "$remote_tmp" =~ ^/home/defaultuser/Downloads/\.officefish\.[[:alnum:]]+$ ]]; then
    remote_tmp=
    printf 'The Jolla did not return an upload filename.\n' >&2
    exit 1
fi

printf 'Uploading %s\n' "$rpm"
if ! scp -O "${ssh_options[@]}" "$file" "$phone:$remote_tmp"; then
    printf 'SCP failed. Retrying the upload over SSH.\n' >&2
    ssh -T "${ssh_options[@]}" "$phone" "cat > '$remote_tmp'" < "$file"
fi
ssh -T "${ssh_options[@]}" "$phone" "set -eu
    printf '%s  %s\\n' '$checksum' '$remote_tmp' | sha256sum -c
    mv -f -- '$remote_tmp' '/home/defaultuser/Downloads/$rpm'
"
remote_tmp=

printf 'Installing the verified RPM. Enter the developer password when prompted.\n'
ssh -t "${ssh_options[@]}" "$phone" "
    devel-su sh -c '
        set -e
        if ! rpm -q libatomic.aarch64 >/dev/null 2>&1; then
            pkcon install libatomic
        fi
        if ! rpm -q declarative-transferengine-qt5 >/dev/null 2>&1; then
            pkcon install declarative-transferengine-qt5
        fi
        rpm -Uvh /home/defaultuser/Downloads/$rpm
        rpm -q harbour-officefish
    '
"
