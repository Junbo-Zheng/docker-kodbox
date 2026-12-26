#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Junbo Zheng
set -euo pipefail

# Pins a kodbox release in the Dockerfile, including its checksum.
#
# Usage: ./check-update.sh            pin the newest upstream release; prints
#                                    nothing and leaves the tree untouched when
#                                    the Dockerfile already pins it
#        ./check-update.sh <version>  pin a given release and print it
#
# Never builds or restarts anything: the caller decides what counts as a
# passed upgrade.

cd "$(dirname "$0")"

REPO=kalcaddle/kodbox
API="https://api.github.com/repos/${REPO}/releases/latest"
API_GIT="https://api.github.com/repos/${REPO}/git"

# Anonymous API calls are rate limited, so use a token when one is around.
auth=()
if [ -n "${GH_TOKEN:-${GITHUB_TOKEN:-}}" ]; then
    auth=(-H "Authorization: Bearer ${GH_TOKEN:-${GITHUB_TOKEN}}")
fi

version=${1:-}
if [ -z "$version" ]; then
    version=$(curl -fsSL -m 30 "${auth[@]}" "$API" |
        sed -n 's/^[[:space:]]*"tag_name":[[:space:]]*"\([^"]*\)",\{0,1\}$/\1/p')
    if ! [[ "$version" =~ ^v?[0-9][0-9.]*$ ]]; then
        echo "cannot read the newest ${REPO} release; pass the version instead: $0 <version>" >&2
        exit 1
    fi
    if [ "$version" = "$(sed -n 's/^ARG KODBOX_VERSION=//p' Dockerfile)" ]; then
        echo "Dockerfile already pins ${version}" >&2
        exit 0
    fi
fi

# The tag reaches a URL, a sed replacement and a git branch name.
if ! [[ "$version" =~ ^v?[0-9][0-9.]*$ ]]; then
    echo "not a release tag: ${version}" >&2
    exit 1
fi

# Resolve the tag to its commit: upstream deletes old tags, so the Dockerfile
# downloads by commit, which stays downloadable afterwards.
ref_json=$(curl -fsSL -m 30 "${auth[@]}" "$API_GIT/ref/tags/${version}" 2>/dev/null ||
    true)
commit=$(sed -n 's/^[[:space:]]*"sha":[[:space:]]*"\([0-9a-f]*\)",\{0,1\}$/\1/p' <<<"$ref_json" |
    head -n 1)
if [ "${#commit}" != 40 ]; then
    # The tag is gone, but upstream marks a release with a "<version> release"
    # commit; take the newest one.
    history=$(curl -fsSL -m 30 "${auth[@]}" \
        "https://api.github.com/repos/${REPO}/commits?per_page=100")
    commit=$(awk -v release="${version} release" '
            /^    "sha":/ { sha = $2 }
            index($0, "\"message\": \"" release) {
                gsub(/[^0-9a-f]/, "", sha)
                print sha
                exit
            }' <<<"$history")
fi
if [ "${#commit}" != 40 ]; then
    echo "cannot resolve ${version} to a commit" >&2
    exit 1
fi

# The comment in the Dockerfile says which release the hash stands for.
commit_json=$(curl -fsSL -m 30 "${auth[@]}" "$API_GIT/commits/${commit}")
date=$(sed -n 's/^[[:space:]]*"date":[[:space:]]*"\([0-9-]\{10\}\).*/\1/p' <<<"$commit_json" |
    head -n 1)
subject=$(sed -n 's/^[[:space:]]*"message":[[:space:]]*"\(.*\)",\{0,1\}$/\1/p' <<<"$commit_json" |
    head -n 1 | tr -c '[:print:]' ' ' | sed -e 's/["\\&|#]//g' -e 's/[[:space:]]*$//')
info="# kodbox ${version}, committed ${date}: ${subject}"

tarball="https://github.com/${REPO}/archive/${commit}.tar.gz"
sha256=$(curl -fsSL -m 300 "$tarball" | sha256sum | cut -d' ' -f1)
if [ "${#sha256}" != 64 ]; then
    echo "cannot download ${tarball}" >&2
    exit 1
fi

sed -i.bak \
    -e "s|^# kodbox [0-9].*|${info}|" \
    -e "s/^ARG KODBOX_VERSION=.*/ARG KODBOX_VERSION=${version}/" \
    -e "s/^ARG KODBOX_COMMIT=.*/ARG KODBOX_COMMIT=${commit}/" \
    -e "s/^ARG KODBOX_SHA256=.*/ARG KODBOX_SHA256=${sha256}/" \
    Dockerfile
rm Dockerfile.bak

echo "${version}"
