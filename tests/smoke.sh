#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Junbo Zheng
set -euo pipefail

# Builds the image, boots a container with the CLI installer enabled and
# checks that kodbox answers on the login page.

cd "$(dirname "$0")/.."

IMAGE=${IMAGE:-docker-kodbox:smoke}
CONTAINER=docker-kodbox-smoke-$$
VOLUME=docker-kodbox-smoke-$$
PORT=${PORT:-18080}
ADMIN_PASS="Smoke-Pass-1$$"

cleanup() {
    docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
    docker volume rm "$VOLUME" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker build -t "$IMAGE" .

docker run -d --name "$CONTAINER" -p "127.0.0.1:${PORT}:80" \
    -v "$VOLUME":/var/www/html/data \
    -e KODBOX_ADMIN_PASSWORD="$ADMIN_PASS" \
    "$IMAGE" >/dev/null

# Wait for Apache to come up behind the one-off install step.
for _ in $(seq 1 30); do
    if curl -fsS -o /dev/null "http://127.0.0.1:${PORT}/"; then
        break
    fi
    sleep 1
done

body=$(curl -fsS "http://127.0.0.1:${PORT}/")
grep -qi 'kodbox' <<<"$body" || {
    echo "login page does not mention kodbox" >&2
    exit 1
}

docker exec "$CONTAINER" test -f /var/www/html/config/setting_user.php ||
    {
        echo "installer did not write config/setting_user.php" >&2
        exit 1
    }

# A fresh container over the same data dir must come up already installed.
docker rm -f "$CONTAINER" >/dev/null
docker run -d --name "$CONTAINER" -p "127.0.0.1:${PORT}:80" \
    -v "$VOLUME":/var/www/html/data \
    "$IMAGE" >/dev/null
for _ in $(seq 1 30); do
    if curl -fsS -o /dev/null "http://127.0.0.1:${PORT}/"; then
        break
    fi
    sleep 1
done
docker exec "$CONTAINER" test -f /var/www/html/config/setting_user.php

echo "smoke test passed"
