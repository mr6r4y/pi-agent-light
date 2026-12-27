#!/bin/bash

set -e

export SHELL="${SHELL:-/bin/bash}"

mkdir -p "/opt/crawl4ai"
pi -p "/crawl4ai-install /opt/crawl4ai"
. /opt/crawl4ai/.venv/bin/activate
mkdir -p "/opt/crawl4ai/ms-playwright"
crawl4ai-setup
