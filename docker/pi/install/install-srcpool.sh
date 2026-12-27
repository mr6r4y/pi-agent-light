#!/bin/bash

set -e

export SHELL="${SHELL:-/bin/bash}"

export VENV="${VENV:-/v}"
. $VENV/bin/activate

SRCPOOL_REPO="git+https://github.com/mr6r4y/srcpool.git"
python -m pip install "$SRCPOOL_REPO"
