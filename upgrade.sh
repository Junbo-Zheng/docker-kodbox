#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Junbo Zheng
set -euo pipefail

# Usage: ./upgrade.sh            upgrade to the newest upstream release tag
#        ./upgrade.sh <version>  upgrade to a given tag, e.g. 1.71.04

cd "$(dirname "$0")"

# check-update.sh resolves "newest", validates the tag and writes the pin.
version=${1:-$(bash check-update.sh)}
if [ -z "$version" ]; then
    version=$(sed -n 's/^ARG KODBOX_VERSION=//p' Dockerfile)
    echo "Dockerfile already pins ${version}; rebuilding"
fi

if [ -f compose.yaml ]; then
    docker compose up -d --build
else
    docker build -t docker-kodbox:latest .
fi
