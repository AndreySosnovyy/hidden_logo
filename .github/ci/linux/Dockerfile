FROM ubuntu:24.04

RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates clang cmake curl git libgtk-3-dev libstdc++-12-dev \
    ninja-build pkg-config unzip xz-utils zip \
    && rm -rf /var/lib/apt/lists/*
