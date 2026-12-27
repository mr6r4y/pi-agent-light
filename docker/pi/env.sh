#!/bin/bash

export VENV="${VENV:-/v}"
export EDITOR="nvim"

export LANG=C.UTF-8
export LC_ALL=C.UTF-8

export NODE_PATH=/root/.npm-global/lib/node_modules

if [ -d "/root/.npm-global/bin" ]; then
    export PATH="/root/.npm-global/bin:$PATH"
fi

if [ -d "/opt/sdkman" ] ; then
    export SDKMAN_DIR="/opt/sdkman"
    [[ -s "$SDKMAN_DIR/bin/sdkman-init.sh" ]] && source "$SDKMAN_DIR/bin/sdkman-init.sh"
fi

if [ -d "/opt/go" ] ; then
    export PATH="/opt/go/bin:/root/go/bin:$PATH"
fi

if [ -d "/root/.cargo" ] ; then
    source "$HOME/.cargo/env"
fi

if [ -d "/opt/zig" ]; then
    export PATH="/opt/zig:$PATH"
fi

if [ -d "/opt/fil-c/build/bin" ]; then
    export PATH="/opt/fil-c/build/bin:$PATH"
fi

if [ -d "/gdb/bin" ]; then
    export PATH="/gdb/bin:$PATH"
fi

if [ -d "/root/.local/bin" ]; then
    export PATH="/root/.local/bin:$PATH"
fi

if [ -d "/opt/local/bin" ]; then
    export PATH="/opt/local/bin:$PATH"
fi

if [ -d "/opt/nvim" ]; then
    export PATH="/opt/nvim/bin:$PATH"
fi

if [ -d "/opt/local/share" ]; then
    export XDG_DATA_HOME="/opt/local/share"
fi
if [ -d "/opt/state" ]; then
    export XDG_STATE_HOME="/opt/state"
fi

if [ -d "/docling/bin" ]; then
    export PATH="/docling/bin:$PATH"
fi

if [ -d "/opt/crawl4ai" ]; then
    export CRAWL4AI_VENV="/opt/crawl4ai/.venv"
    export TRAFILATURA_VENV="/opt/crawl4ai/.trafilatura-venv"
fi

if [ -d "/opt/aseprite/bin/" ]; then
    export PATH="/opt/aseprite/bin:$PATH"
fi

source "$VENV/bin/activate"

export TESSDATA_PREFIX=/r/github.com/tesseract-ocr/tessdata_best

# Aliases
alias v=nvim
alias pbcopy='xclip -selection clipboard'
alias pbpaste='xclip -selection clipboard -o'
