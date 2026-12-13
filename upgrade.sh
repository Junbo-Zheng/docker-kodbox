#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Junbo Zheng
set -euo pipefail

# Usage: ./upgrade.sh            upgrade to the newest upstream release tag
#        ./upgrade.sh <version>  upgrade to a given tag, e.g. 1.71.04

cd "$(dirname "$0")"

REPO=kalcaddle/kodbox
API="https://api.github.com/repos/${REPO}/tags?per_page=100"

version=${1:-}
if [ -z "$version" ]; then
    version=$(curl -fsSL -m 30 "$API" |
        sed -n 's/^[[:space:]]*"name":[[:space:]]*"\(v\{0,1\}[0-9][0-9.]*\)",\{0,1\}$/\1/p' |
        sort -V | tail -1)
    if [ -z "$version" ]; then
        echo "cannot list ${REPO} tags; pass the version manually: $0 <version>" >&2
        exit 1
    fi
fi

current=$(sed -n 's/^ARG KODBOX_VERSION=//p' Dockerfile)
if [ "$version" = "$current" ]; then
    echo "Dockerfile already pins ${version}; rebuilding"
fi

tarball="https://github.com/${REPO}/archive/refs/tags/${version}.tar.gz"
sha256=$(curl -fsSL -m 300 "$tarball" | sha256sum | cut -d' ' -f1)
if [ "${#sha256}" != 64 ]; then
    echo "cannot download ${tarball}" >&2
    exit 1
fi

sed -i.bak \
    -e "s/^ARG KODBOX_VERSION=.*/ARG KODBOX_VERSION=${version}/" \
    -e "s/^ARG KODBOX_SHA256=.*/ARG KODBOX_SHA256=${sha256}/" \
    Dockerfile
rm Dockerfile.bak
echo "pinned kodbox ${version} (sha256 ${sha256})"

if [ -f compose.yaml ]; then
    docker compose up -d --build
else
    docker build -t docker-kodbox:latest .
fi
