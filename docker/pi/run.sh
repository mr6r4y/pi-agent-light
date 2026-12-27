#!/bin/bash

source /root/env.sh

HOST_IP_P="${HOST_IP//\./\\.}"
sed -i "s/HOST_IP/${HOST_IP_P}/g" /root/.pi/agent/mcp.json

if [ "$SIDEBAR_ON" = "1" ]; then
  exec tmux new-session -s pi-session -n pi \
    bash -c '
      workmux sidebar on --position left
      exec pi "$@"
      ' bash "$@"
else
  exec tmux new-session -s pi-session pi "$@"
fi
