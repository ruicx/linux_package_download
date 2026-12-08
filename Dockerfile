FROM ubuntu:24.04

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates distro-info-data dnf rpm ubuntu-keyring \
    && rm -rf /var/lib/apt/lists/*

ENV DEB_DOWNLOAD_ROOT=/downloads
COPY download.sh /usr/local/lib/package-download/download.sh
ENTRYPOINT ["bash", "/usr/local/lib/package-download/download.sh"]
