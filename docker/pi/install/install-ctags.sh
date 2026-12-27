#!/usr/bin/env bash
set -euo pipefail

# Clone, build, and install the latest Universal Ctags.
# Override defaults with environment variables, e.g.:
#   PREFIX=$HOME/.local WORKDIR=/tmp/ctags-build ./install-ctags.sh

REPO_URL="${CTAGS_REPO_URL:-https://github.com/universal-ctags/ctags.git}"
PREFIX="${PREFIX:-/usr/local}"
WORKDIR="${WORKDIR:-/tmp/ctags-build}"
SRC_DIR="$WORKDIR/ctags"
JOBS="${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}"

main() {
  rm -rf "$SRC_DIR"
  mkdir -p "$WORKDIR"

  git clone --depth 1 "$REPO_URL" "$SRC_DIR"
  cd "$SRC_DIR"

  ./autogen.sh
  ./configure --prefix="$PREFIX"
  make -j"$JOBS"

  if [[ -w "$PREFIX" || -w "$(dirname "$PREFIX")" ]]; then
    make install
  else
    run_as_root make install
  fi

  echo "Installed: $PREFIX/bin/ctags"
  "$PREFIX/bin/ctags" --version | head -n 1 || true
}

main "$@"
