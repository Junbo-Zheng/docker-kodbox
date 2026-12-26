#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Junbo Zheng
set -euo pipefail

# Service lifecycle wrapper around docker compose.
# Usage: ./kodbox.sh <install|start|stop|restart|status|logs|upgrade|backup|restore|help>

cd "$(dirname "$0")"

usage() {
    cat <<'EOF'
Usage: ./kodbox.sh <command>

Commands:
  install   Create .env from .env.example (kept if present), build and start
  start     Start a stopped service
  stop      Stop the service; data is kept
  restart   Restart the service
  status    Show container state and the URL to open
  logs      Follow the service log (Ctrl-C to stop)
  upgrade   Move to the newest kodbox release (see ./upgrade.sh <version>)
  backup    Save data/ and .env to a tarball (default: backups/kodbox-<version>-<time>.tar.gz)
  restore   Replace data/ and .env with a backup: ./kodbox.sh restore <file>
  help      Show this help
EOF
}

IMAGE=docker-kodbox:latest

compose() {
    docker compose "$@"
}

# data/ is owned by the web user inside the container; run as root there so
# no sudo is needed on the host.
as_root() {
    docker run --rm -i -v "$PWD:/work" -w /work "$IMAGE" "$@"
}

ensure_image() {
    docker image inspect "$IMAGE" >/dev/null 2>&1 || compose build >/dev/null
}

# The service is stopped while archiving so the SQLite database is not
# mid-write; it is started again only if it was running before.
backup() {
    if [ ! -d data ]; then
        echo "nothing to back up: data/ does not exist" >&2
        exit 1
    fi
    ensure_image
    version=$(sed -n 's/^ARG KODBOX_VERSION=//p' Dockerfile)
    file=${1:-backups/kodbox-${version}-$(date +%Y%m%d-%H%M%S).tar.gz}
    mkdir -p "$(dirname "$file")"
    running=$(compose ps --status running -q kodbox)
    if [ -n "$running" ]; then compose stop >/dev/null; fi
    if [ -f .env ]; then
        as_root tar -czf - data .env >"$file"
    else
        as_root tar -czf - data >"$file"
    fi
    if [ -n "$running" ]; then compose start >/dev/null; fi
    echo "saved $file"
}

restore() {
    if [ -z "${1:-}" ] || [ ! -f "$1" ]; then
        echo "backup file not found: ${1:-}" >&2
        exit 1
    fi
    ensure_image
    compose stop >/dev/null 2>&1 || true
    # Wipe data/ first so files from the current install do not mix in.
    as_root sh -c 'rm -rf data && tar -xzf -' <"$1"
    compose up -d >/dev/null
    echo "restored $1"
}

case "${1:-help}" in
install)
    [ -f .env ] || cp .env.example .env
    compose up -d --build
    echo "open http://localhost$(sed -n 's/^KODBOX_PORT=/:/p' .env)"
    ;;
start) compose up -d ;;
stop) compose stop ;;
restart) compose restart ;;
status)
    compose ps
    echo "open http://localhost$(sed -n 's/^KODBOX_PORT=/:/p' .env)"
    ;;
logs) compose logs -f ;;
upgrade) exec ./upgrade.sh "${2:-}" ;;
backup) backup "${2:-}" ;;
restore) restore "${2:-}" ;;
help | -h | --help) usage ;;
*)
    echo "unknown command: $1" >&2
    usage >&2
    exit 1
    ;;
esac
