# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Junbo Zheng

# The official php image has no Ubuntu variant, so PHP and Apache come from apt.
FROM ubuntu:26.04

ARG KODBOX_VERSION=1.72.03
ARG KODBOX_SHA256=8d9db34a5957f2e540912e0073bf13679b5e62dd357628ea8c3a1b6a1fb0a76a

LABEL org.opencontainers.image.title="docker-kodbox" \
      org.opencontainers.image.description="kodbox web file manager on PHP + Apache" \
      org.opencontainers.image.source="https://github.com/kalcaddle/kodbox" \
      org.opencontainers.image.version="${KODBOX_VERSION}"

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        apache2 libapache2-mod-php8.3 \
        php8.3-curl php8.3-gd php8.3-intl php8.3-mbstring php8.3-mysql \
        php8.3-sqlite3 php8.3-xml php8.3-zip \
 && rm -rf /var/lib/apt/lists/* \
 && echo 'ServerName localhost' >/etc/apache2/conf-available/servername.conf \
 && a2enconf servername >/dev/null

# The installer writes config/setting_user.php and data/ as the web user.
ADD --checksum=sha256:${KODBOX_SHA256} \
    https://github.com/kalcaddle/kodbox/archive/refs/tags/${KODBOX_VERSION}.tar.gz \
    /tmp/kodbox.tar.gz
RUN tar -xzf /tmp/kodbox.tar.gz -C /var/www/html --strip-components=1 \
 && rm /tmp/kodbox.tar.gz \
 && rm -f /var/www/html/index.html \
 && chown -R www-data:www-data /var/www/html \
 && cp -a /var/www/html/data /usr/src/kodbox-data

# kodbox resolves its default storage path against the working directory.
WORKDIR /var/www/html
COPY docker-entrypoint.sh /usr/local/bin/
COPY kodbox.ini /etc/php/8.3/apache2/conf.d/kodbox.ini

EXPOSE 80
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["apache2ctl", "-D", "FOREGROUND"]
