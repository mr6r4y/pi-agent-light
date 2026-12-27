#!/usr/bin/env bash
# Build and install the latest stable tmux release.
#
# Optional environment variables:
#   PREFIX=/usr/local          Installation prefix
#   JOBS=<number>              Parallel build jobs
#   SKIP_DEPENDENCIES=1        Do not install build dependencies

set -Eeuo pipefail

readonly TMUX_REPOSITORY="https://github.com/tmux/tmux"
PREFIX="${PREFIX:-/usr/local}"
SKIP_DEPENDENCIES="${SKIP_DEPENDENCIES:-0}"

log() {
    printf '==> %s\n' "$*"
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

run_as_root() {
    if (( EUID == 0 )); then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        die "root privileges are required; rerun as root or install sudo"
    fi
}

install_dependencies() {
    if [[ "$SKIP_DEPENDENCIES" == "1" ]]; then
        log "Skipping build dependency installation"
        return
    fi

    log "Installing build dependencies"
    if command -v apt-get >/dev/null 2>&1; then
        run_as_root env DEBIAN_FRONTEND=noninteractive apt-get update
        run_as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
            build-essential bison pkg-config libevent-dev libncurses-dev \
            ca-certificates curl
    elif command -v dnf >/dev/null 2>&1; then
        run_as_root dnf install -y \
            gcc make bison pkgconf-pkg-config libevent-devel ncurses-devel \
            ca-certificates curl
    elif command -v yum >/dev/null 2>&1; then
        run_as_root yum install -y \
            gcc make bison pkgconfig libevent-devel ncurses-devel \
            ca-certificates curl
    elif command -v zypper >/dev/null 2>&1; then
        run_as_root zypper --non-interactive install \
            gcc make bison pkg-config libevent-devel ncurses-devel \
            ca-certificates curl
    elif command -v apk >/dev/null 2>&1; then
        run_as_root apk add \
            build-base bison pkgconf libevent-dev ncurses-dev \
            ca-certificates curl
    elif command -v pacman >/dev/null 2>&1; then
        run_as_root pacman -Syu --needed --noconfirm \
            base-devel bison pkgconf libevent ncurses ca-certificates curl
    elif command -v brew >/dev/null 2>&1; then
        brew install bison pkg-config libevent ncurses curl
    elif command -v pkg >/dev/null 2>&1; then
        run_as_root pkg install -y bison pkgconf libevent ncurses curl ca_root_nss
    else
        die "no supported package manager found; install a C compiler, make, bison/yacc, pkg-config, libevent 2.x, ncurses, curl, and tar"
    fi
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

detect_jobs() {
    if [[ -n "${JOBS:-}" ]]; then
        [[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || die "JOBS must be a positive integer"
        printf '%s\n' "$JOBS"
    elif command -v nproc >/dev/null 2>&1; then
        nproc
    elif command -v getconf >/dev/null 2>&1; then
        getconf _NPROCESSORS_ONLN 2>/dev/null || printf '1\n'
    elif command -v sysctl >/dev/null 2>&1; then
        sysctl -n hw.ncpu 2>/dev/null || printf '1\n'
    else
        printf '1\n'
    fi
}

install_dependencies

for command_name in curl tar make pkg-config; do
    require_command "$command_name"
done
if ! command -v cc >/dev/null 2>&1 && \
   ! command -v gcc >/dev/null 2>&1 && \
   ! command -v clang >/dev/null 2>&1; then
    die "no C compiler found"
fi
if ! command -v yacc >/dev/null 2>&1 && ! command -v bison >/dev/null 2>&1; then
    die "neither yacc nor bison was found"
fi

jobs="$(detect_jobs)"

log "Finding the latest stable tmux release"
if ! release_url="$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' \
    "$TMUX_REPOSITORY/releases/latest")"; then
    die "could not determine the latest tmux release"
fi

release_url="${release_url%/}"
version="${release_url##*/}"
if [[ ! "$version" =~ ^[0-9]+(\.[0-9]+)+[a-z]?$ ]]; then
    die "unexpected latest release tag: $version"
fi

work_dir="$(mktemp -d "${TMPDIR:-/tmp}/tmux-build.XXXXXXXX")"
trap 'rm -rf -- "$work_dir"' EXIT
archive="$work_dir/tmux-$version.tar.gz"
source_dir="$work_dir/tmux-$version"
archive_url="$TMUX_REPOSITORY/releases/download/$version/tmux-$version.tar.gz"

log "Downloading tmux $version"
curl -fL --retry 3 --output "$archive" "$archive_url"

log "Extracting source"
tar -xzf "$archive" -C "$work_dir"
[[ -x "$source_dir/configure" ]] || die "release archive has an unexpected layout"

log "Building tmux $version with $jobs job(s)"
cd "$source_dir"
./configure --prefix="$PREFIX"
make -j"$jobs"

log "Installing tmux into $PREFIX"
run_as_root make install

installed_binary="$PREFIX/bin/tmux"
[[ -x "$installed_binary" ]] || die "installation completed but $installed_binary was not found"
log "Installed $($installed_binary -V) at $installed_binary"
