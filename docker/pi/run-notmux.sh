#!/bin/bash

source /root/env.sh

HOST_IP_P="${HOST_IP//\./\\.}"
sed -i "s/HOST_IP/${HOST_IP_P}/g" /root/.pi/agent/mcp.json

pi "$@"
