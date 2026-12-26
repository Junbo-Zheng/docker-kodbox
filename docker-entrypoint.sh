#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Junbo Zheng
set -euo pipefail

KODBOX_HOME=/var/www/html
DATA_DIR="$KODBOX_HOME/data"
SETTING_FILE="$KODBOX_HOME/config/setting_user.php"
# The installer config lives outside data/, so keep a copy that survives a
# container rebuild.
SAVED_SETTING="$DATA_DIR/setting_user.php"

# Bind-mounted data dirs arrive root-owned; the web user must own them.
# A bind mount starts empty and hides data/ shipped in the image; restore the
# files that are missing, the same way Docker seeds an empty named volume.
if [ "$(id -u)" = 0 ]; then
    cp -a --update=none /usr/src/kodbox-data/. "$DATA_DIR/"
    chown -R www-data:www-data "$DATA_DIR"
fi

if [ -f "$SAVED_SETTING" ]; then
    cp "$SAVED_SETTING" "$SETTING_FILE"
    chown www-data:www-data "$SETTING_FILE"
fi

# kodbox ships a CLI installer; run it once when an admin password is given.
if [ -n "${KODBOX_ADMIN_PASSWORD:-}" ] && [ ! -f "$SETTING_FILE" ]; then
    install_args=(
        --database "${KODBOX_DB_TYPE:-sqlite}"
        --user-name "${KODBOX_ADMIN_USER:-admin}"
        --user-pass "$KODBOX_ADMIN_PASSWORD"
        --language "${KODBOX_LANGUAGE:-zh}"
    )
    if [ "${KODBOX_DB_TYPE:-sqlite}" = mysql ]; then
        install_args+=(
            --database-host "${KODBOX_DB_HOST:?KODBOX_DB_HOST is required for mysql}"
            --database-name "${KODBOX_DB_NAME:?KODBOX_DB_NAME is required for mysql}"
            --database-user "${KODBOX_DB_USER:?KODBOX_DB_USER is required for mysql}"
            --database-pass "${KODBOX_DB_PASSWORD:?KODBOX_DB_PASSWORD is required for mysql}"
        )
    fi
    runuser -u www-data -- php "$KODBOX_HOME/index.php" "install/index/auto" "${install_args[@]}"
    cp "$SETTING_FILE" "$SAVED_SETTING"
fi

exec "$@"
