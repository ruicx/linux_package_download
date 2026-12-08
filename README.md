# Debian Package Downloader

Download Ubuntu `.deb` packages and their required dependencies into a local directory. The current target is Ubuntu 18.04 (Bionic) for ARM64.

## Windows

Start Docker Desktop in Linux container mode and open PowerShell 5.1 or later in this directory. [Docker Desktop setup](https://docs.docker.com/desktop/setup/install/windows-install/)

```powershell
.\download.ps1
```

The default download includes `libboost-all-dev`, `libconsole-bridge-dev`, and `libopencv-dev`. The wrapper builds the image with Docker's local build cache, runs a temporary container, and saves the packages under `downloads/ubuntu-18.04/arm64/`.

Pass package names to choose a different set. APT also accepts an exact version from the target repositories in `name=version` form. `-OutputDirectory` changes the root under which the tool creates the system and architecture directories.

```powershell
.\download.ps1 -Packages libconsole-bridge-dev,libopencv-core-dev -OutputDirectory 'D:\Offline Packages'
```

## Linux or CI

```bash
docker build -f Dockerfile -t deb-download:local .
mkdir -p downloads
docker run --rm --user "$(id -u):$(id -g)" \
    --mount "type=bind,source=$PWD/downloads,target=/downloads" \
    deb-download:local libconsole-bridge-dev
```

The container uses Ubuntu 24.04 for its APT tools. APT selects ARM64 packages from the signed Bionic, Bionic Updates, and Bionic Security indexes and resolves required dependencies against an empty installed-package list. The download can run on a host with a different CPU architecture. Repeated runs in the same output directory add or replace package files by filename.
