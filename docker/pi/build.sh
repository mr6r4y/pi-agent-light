#!/bin/bash

SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"
set -e
OLDDIR=$(pwd)

IMAGE_NAME="pi-agent-light"
BASE_PATH="$HOME/workspace"
OPT="${OPT:-$BASE_PATH/pi-agent-opt}"
PI_EXT="${PI_EXT:-$BASE_PATH/pi-agent-ext}"
WSPSTORE="${WSPSTORE:-$BASE_PATH/pi-agent-storage}"
VENVLOCAL="${VENVLOCAL:-$BASE_PATH/pi-agent-venv}"
PI_LOCAL_EXT="${PI_LOCAL_EXT:-$BASE_PATH/pi-agent-ext}"
NOW="$(date +%s)"
UPDATE_DATE="${UPDATE_DATE:-$NOW}"

function launch() {
  local -a args

  args+=(docker buildx build)
  args+=(--build-arg UPDATE_DATE=$UPDATE_DATE)
  args+=(--build-context "pi-local-ext=$PI_LOCAL_EXT")
  if [ -d "$OPT" ]; then
    args+=(--build-context "opt=$OPT")
  fi
  if [ -d "$PI_EXT" ]; then
    args+=(--build-context "pi-agent-ext=$PI_EXT")
  fi
  if [ -d "$VENVLOCAL" ]; then
    args+=(--build-context "venv=$VENVLOCAL")
  fi
  args+=(-t "$IMAGE_NAME" .)

  echo "Executing: " ${args[@]}
  "${args[@]}"
}

cd $SCRIPT_DIR
launch
cd $OLDDIR
