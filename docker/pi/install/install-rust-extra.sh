#!/bin/bash

set -e

export SHELL="${SHELL:-/bin/bash}"

if [ -d "/root/.cargo" ] ; then
    source "$HOME/.cargo/env"
fi

if ! command -v tokei >/dev/null 2>&1; then
  cargo install tokei
  cargo install gitui --locked
fi

cargo install --locked tree-sitter-cli
cargo install workmux
