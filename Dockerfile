FROM ubuntu:24.04

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates ubuntu-keyring \
    && rm -rf /var/lib/apt/lists/*

ENV DEB_DOWNLOAD_ROOT=/downloads
COPY download_bionic_arm64.sh /usr/local/lib/deb-download/download_bionic_arm64.sh
ENTRYPOINT ["bash", "/usr/local/lib/deb-download/download_bionic_arm64.sh"]
