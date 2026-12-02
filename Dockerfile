FROM php:8.6-apache

# Apply Debian security fixes released since the upstream php image was last built.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get -y upgrade \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# PHP extensions are built in here, never taken on trust from the base image: php:8.6-apache
# dropped mbstring (8.4 had it) and broke Carotu on 2026-12-03. Build headers are removed
# afterwards; the runtime libraries the new extensions link against are kept (apt-mark manual).
ARG PHP_EXTENSIONS="bcmath exif gd gettext intl mbstring mysqli pdo_mysql sockets zip"
RUN set -eux; \
    savedAptMark="$(apt-mark showmanual)"; \
    apt-get update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        libfreetype-dev libjpeg62-turbo-dev libpng-dev libwebp-dev \
        libicu-dev libonig-dev libzip-dev; \
    docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp; \
    docker-php-ext-install -j"$(nproc)" $PHP_EXTENSIONS; \
    apt-mark auto '.*' > /dev/null; \
    [ -z "$savedAptMark" ] || apt-mark manual $savedAptMark > /dev/null; \
    find /usr/local/lib/php/extensions -type f -name '*.so' -exec ldd '{}' ';' \
      | awk '/=>/ { so = $(NF-1); if (index(so, "/usr/local/") == 1) next; gsub("^/(usr/)?", "", so); print so }' \
      | sort -u | xargs -r dpkg-query --search | cut -d: -f1 | sort -u | xargs -r apt-mark manual; \
    DEBIAN_FRONTEND=noninteractive apt-get purge -y --auto-remove -o APT::AutoRemove::RecommendsImportant=false; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/*

# The build fails if any extension an app relies on is missing (from the base image or from
# above), so a broken image is never pushed. "Zend_OPcache" is checked as "Zend OPcache".
ARG PHP_REQUIRED="bcmath ctype curl dom exif fileinfo filter gd gettext iconv intl json mbstring mysqli openssl pdo pdo_mysql pdo_sqlite session simplexml sockets sqlite3 tokenizer xml xmlreader xmlwriter zip zlib Zend_OPcache"
RUN set -e; missing=""; \
    for ext in $PHP_REQUIRED; do \
      [ "$ext" = "Zend_OPcache" ] && ext="Zend OPcache"; \
      php -r 'exit(extension_loaded($argv[1]) ? 0 : 1);' "$ext" || missing="$missing [$ext]"; \
    done; \
    if [ -n "$missing" ]; then echo "Missing PHP extensions:$missing" >&2; exit 1; fi; \
    php -r 'echo mb_substr("ok-mbstring", 0, 2), " gd ", gd_info()["GD Version"], PHP_EOL;'

RUN a2enmod unique_id rewrite headers
