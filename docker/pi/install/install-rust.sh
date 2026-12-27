#!/bin/bash

set -e

export SHELL="${SHELL:-/bin/bash}"

mkdir -p /opt/rustup /opt/cargo

curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs -o /root/rustup.sh
chmod +x /root/rustup.sh

/root/rustup.sh -y
