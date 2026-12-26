# docker-kodbox

[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![CI](https://github.com/Junbo-Zheng/docker-kodbox/actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)

One-command Docker deployment of [kodbox](https://github.com/kalcaddle/kodbox), a self-hosted web file manager and online code editor written in PHP.

The image is based on Ubuntu 26.04 and bundles its PHP 8.5, Apache and the extensions kodbox needs, downloads a checksum-pinned kodbox release at build time, and can run kodbox's own CLI installer on first boot so the login page is ready without clicking through the web setup.

## Features

- **One command to deploy**: `docker compose up -d --build` builds the image and starts the service.
- **Zero-config storage**: SQLite by default, no database container required. MySQL is supported through environment variables.
- **Automatic first-boot install**: set an admin password and the entrypoint installs kodbox for you; skip it and you get the web installer instead.
- **Persistent data**: files and the installed configuration live in one mounted directory and survive container rebuilds.

## Prerequisites

- Docker with BuildKit (the Dockerfile uses `ADD --checksum`)
- Docker Compose v2, for the compose-based deployment
- `curl`, used by `upgrade.sh`, `check-update.sh` and the smoke test to fetch releases from GitHub

## Usage

The `kodbox.sh` script wraps the everyday commands:

```bash
./kodbox.sh install   # first run: create .env, build, start
./kodbox.sh status    # container state and the URL to open
./kodbox.sh logs      # follow the log
./kodbox.sh stop      # stop, data is kept
./kodbox.sh start     # start again
./kodbox.sh upgrade   # move to the newest kodbox release
./kodbox.sh backup    # save data/ and .env to backups/kodbox-<version>-<time>.tar.gz
./kodbox.sh restore backups/<file>.tar.gz   # replace data/ and .env with a backup
```

`install` copies `.env.example` to `.env` only when `.env` does not exist yet.

### Backup and restore

`backup` stops the service while archiving so the SQLite database is consistent, then starts it again if it was running. `restore` stops the service, replaces `data/` and `.env` with the archive's content and starts the service; anything currently in `data/` is discarded.

To move the instance to another machine, copy the backup tarball and the repository, then run `./kodbox.sh restore <tarball>` in the repository on the new machine. The archive already contains `.env`, so no configuration is needed.

### With Docker Compose

1. Copy the example environment file and set an admin password:

   ```bash
   cp .env.example .env
   # edit .env: KODBOX_ADMIN_PASSWORD=<your password>
   ```

1. Build and start:

   ```bash
   docker compose up -d --build
   ```

1. Open <http://localhost:8080> and sign in as the configured admin user.

### With plain Docker

```bash
docker build -t kodbox .
docker run -d --name kodbox -p 8080:80 \
  -v "$(pwd)/data:/var/www/html/data" \
  -e KODBOX_ADMIN_PASSWORD='<your password>' \
  kodbox
```

Leave out `KODBOX_ADMIN_PASSWORD` to install through the web interface instead.

> [!NOTE]
> Only the data directory is persisted. Run the container with a data volume from the first start, otherwise files stored inside the container are lost when it is recreated.

## Configuration

| Variable | Default | Description |
|---|---|---|
| `KODBOX_PORT` | `8080` | Host port (compose only) |
| `KODBOX_ADMIN_USER` | `admin` | Admin user name for the automatic install |
| `KODBOX_ADMIN_PASSWORD` | *(empty)* | When set, kodbox is installed on first boot. At least 8 characters with 3 of: digit, lowercase, uppercase, special character (only `~ ! @ # $ % ^ & *` count) |
| `KODBOX_DB_TYPE` | `sqlite` | `sqlite` or `mysql` |
| `KODBOX_DB_HOST` | *(empty)* | MySQL host, required for `mysql` |
| `KODBOX_DB_NAME` | *(empty)* | MySQL database name, required for `mysql` |
| `KODBOX_DB_USER` | *(empty)* | MySQL user, required for `mysql` |
| `KODBOX_DB_PASSWORD` | *(empty)* | MySQL password, required for `mysql` |
| `KODBOX_LANGUAGE` | `zh` | Installer language, `zh` or `en` (not exposed by compose) |

Build-time arguments: `KODBOX_VERSION` (defaults to the release pinned in the `Dockerfile`), `KODBOX_COMMIT` (the commit of that release; the tarball is downloaded by commit because upstream deletes old release tags) and `KODBOX_SHA256` (checksum of the release tarball). All three change together.

## Upgrading

The kodbox release is pinned in the `Dockerfile` and never changes on its own.

A scheduled workflow (`.github/workflows/update.yml`) checks for a new upstream release every Monday at 08:00 Asia/Shanghai. When it finds one, it pins the version, its commit and the checksum, runs the smoke test on the result and opens a pull request only when that test passes. Merge the pull request, then update your local deployment as shown below.

### Applying a merged update

Pulling the repository only changes the files; the running container keeps the image it was built from. Rebuild after every pull that changes the `Dockerfile`:

```bash
./kodbox.sh backup            # optional: a new release may migrate the database
git pull
docker compose up -d --build
docker inspect kodbox --format '{{index .Config.Labels "org.opencontainers.image.version"}}'
```

The last command prints the release the container runs, which must match `KODBOX_VERSION` in the `Dockerfile`. The old container serves requests until the new image is ready. Files and settings in the data directory are kept.

### Moving to the newest release yourself

```bash
./upgrade.sh
# or
./kodbox.sh upgrade
```

The script looks up the latest release tag on GitHub, updates the pinned version, its commit and the checksum, then rebuilds and restarts the container. Files and settings in the data directory are kept.

If GitHub's API is unreachable, pass the version yourself:

```bash
./upgrade.sh 1.72.04
```

Without the script, edit `KODBOX_VERSION`, `KODBOX_COMMIT` and `KODBOX_SHA256` in the `Dockerfile` by hand and run `docker compose up -d --build`.

## Development

Run the smoke test, which builds the image, boots a container with the automatic install and checks the login page:

```bash
bash tests/smoke.sh
```

Lint the shell scripts:

```bash
shellcheck docker-entrypoint.sh upgrade.sh check-update.sh tests/smoke.sh
```

## License

This project is licensed under the Apache License, Version 2.0. See
[LICENSE](LICENSE) or <https://www.apache.org/licenses/LICENSE-2.0> for the
full text.

kodbox itself is licensed under GPLv3 by its upstream authors; this repository contains only the Docker packaging and downloads kodbox at build time.
