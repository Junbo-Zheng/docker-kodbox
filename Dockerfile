# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Junbo Zheng

# The official php image has no Ubuntu variant, so PHP and Apache come from apt.
FROM ubuntu:26.04

# kodbox 1.72.03, committed 2026-12-24: 1.72.03 release
# Upstream deletes old release tags; the commit archive outlives them.
ARG KODBOX_VERSION=1.72.03
ARG KODBOX_COMMIT=07e1a234c145e31ccd848cfc72fc3809e038efbc
ARG KODBOX_SHA256=d1641588e85cb565acefc598deb92e663756f0268d78256c68cfe46884fcd6b5

LABEL org.opencontainers.image.title="docker-kodbox" \
      org.opencontainers.image.description="kodbox web file manager on PHP + Apache" \
      org.opencontainers.image.source="https://github.com/kalcaddle/kodbox" \
      org.opencontainers.image.version="${KODBOX_VERSION}"

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        apache2 libapache2-mod-php8.5 \
        php8.5-curl php8.5-gd php8.5-intl php8.5-mbstring php8.5-mysql \
        php8.5-sqlite3 php8.5-xml php8.5-zip \
 && rm -rf /var/lib/apt/lists/* \
 && echo 'ServerName localhost' >/etc/apache2/conf-available/servername.conf \
 && a2enconf servername >/dev/null

# The installer writes config/setting_user.php and data/ as the web user.
ADD --checksum=sha256:${KODBOX_SHA256} \
    https://github.com/kalcaddle/kodbox/archive/${KODBOX_COMMIT}.tar.gz \
    /tmp/kodbox.tar.gz
RUN tar -xzf /tmp/kodbox.tar.gz -C /var/www/html --strip-components=1 \
 && rm /tmp/kodbox.tar.gz \
 && rm -f /var/www/html/index.html \
 && chown -R www-data:www-data /var/www/html \
 && cp -a /var/www/html/data /usr/src/kodbox-data

# kodbox resolves its default storage path against the working directory.
WORKDIR /var/www/html
COPY docker-entrypoint.sh /usr/local/bin/
COPY kodbox.ini /etc/php/8.5/apache2/conf.d/kodbox.ini

EXPOSE 80
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["apache2ctl", "-D", "FOREGROUND"]
