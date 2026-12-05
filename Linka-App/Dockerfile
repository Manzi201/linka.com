# Multi-stage build for Flutter Web on Render

# Stage 1: Build Stage
FROM ubuntu:22.04 AS build-env

# Prerequisites
RUN apt-get update && apt-get install -y \
    curl \
    git \
    wget \
    unzip \
    libgconf-2-4 \
    gdb \
    libstdc++6 \
    libglu1-mesa \
    fonts-droid-fallback \
    python3 \
    && apt-get clean

# Fix for "tar: Cannot change ownership" issue on Render/Docker
# We create a wrapper for tar that ignores ownership preservation
RUN mv /usr/bin/tar /usr/bin/tar.real
RUN echo '#!/bin/sh\n/usr/bin/tar.real --no-same-owner "$@"' > /usr/bin/tar
RUN chmod +x /usr/bin/tar

# Setup Flutter SDK - pinned to same version as local dev
RUN git clone https://github.com/flutter/flutter.git -b stable /usr/local/flutter \
    && cd /usr/local/flutter \
    && git checkout 90673a4eef
ENV PATH="/usr/local/flutter/bin:/usr/local/flutter/bin/cache/dart-sdk/bin:${PATH}"

# Force Flutter to only download web-related artifacts
# --no-android and --no-ios prevent it from trying to download Gradle/Mobile SDKs
RUN flutter precache --web --no-android --no-ios --no-linux --no-macos --no-windows --no-fuchsia

# Copy app files
WORKDIR /app
COPY . .

# Build for web
RUN flutter pub get
RUN flutter build web --release --no-wasm-dry-run --verbose

# Stage 2: Serving Stage
FROM nginx:stable-alpine

# Copy the build output
COPY --from=build-env /app/build/web /usr/share/nginx/html

# Copy custom Nginx config for SPA routing
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
