#!/bin/bash

set -e

export SHELL="${SHELL:-/bin/bash}"

GO_ARCH="go1.27.0.linux-amd64.tar.gz"

wget "https://go.dev/dl/$GO_ARCH"
tar -C / -xzf $GO_ARCH
rm $GO_ARCH
mv /go /opt

export PATH="/opt/go/bin:$PATH"

go install github.com/go-task/task/v3/cmd/task@latest
go install github.com/rtalexk/demux@latest
