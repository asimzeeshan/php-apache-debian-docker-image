FROM php:8.6-apache

# Apply Debian security fixes released since the upstream php image was last built.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get -y upgrade \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# PHP extensions the apps need. The official php:8.6 image no longer bundles mbstring (8.4 did),
# so every extension an app relies on is installed here explicitly (Carotu 500 on 2026-12-03).
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends libonig-dev \
 && docker-php-ext-install -j"$(nproc)" mbstring \
 && apt-get purge -y --auto-remove libonig-dev \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends libonig5 \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

RUN a2enmod unique_id rewrite headers
