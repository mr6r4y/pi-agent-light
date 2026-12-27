#!/bin/bash

set -e

export SHELL="${SHELL:-/bin/bash}"

if [ -d "/root/.cargo" ] ; then
    source "$HOME/.cargo/env"
fi

if ! command -v sk >/dev/null 2>&1; then
    cargo install skim
    cargo install --locked bat
    cargo install exa
    cargo install ripgrep
    cargo install fd-find
fi

mkdir -p /root/.local/bin
ln -s /r/codeberg.org/mr6r4y/sf/bin/seek /root/.local/bin/s
ln -s /r/codeberg.org/mr6r4y/sf/bin/seek-fd /root/.local/bin/sf
ln -s /r/codeberg.org/mr6r4y/sf/bin/seek-elf /root/.local/bin/se
