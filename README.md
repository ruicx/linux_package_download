# Offline Package Downloader

Download Ubuntu `.deb` or openEuler `.rpm` packages with their required dependencies for a selected release and architecture. The defaults are Ubuntu 18.04 and ARM64.

## Package list

Save a UTF-8 text file with one package per line. Blank lines and lines beginning with `#` are ignored, and Windows line endings are supported.

```text
curl
git
```

APT accepts exact versions as `name=version`. For openEuler, use an RPM name or a `name-version-release` specification.

## Windows

Start Docker Desktop in Linux container mode and open PowerShell 5.1 or later in this directory. [Docker Desktop setup](https://docs.docker.com/desktop/setup/install/windows-install/)

```powershell
.\download.ps1
```

The default download includes `libboost-all-dev`, `libconsole-bridge-dev`, and `libopencv-dev`. PowerShell builds the image using the local Docker cache and runs a temporary container.

Use `-PackageFile` to read a text file and `-Packages` to pass package names directly. You can combine them. `-OutputDirectory` sets the output root.

```powershell
.\download.ps1 -Distribution ubuntu -Release '24.04' -Architecture amd64 -PackageFile .\packages.txt
.\download.ps1 -Distribution openeuler -Release 24.03-LTS-SP3 -Architecture aarch64 -PackageFile .\packages.txt
.\download.ps1 -Packages libconsole-bridge-dev,libopencv-core-dev -OutputDirectory 'D:\Offline Packages'
```

## Linux or CI

```bash
docker build -f Dockerfile -t deb-download:local .
mkdir -p downloads
docker run --rm --user "$(id -u):$(id -g)" \
    --mount "type=bind,source=$PWD/downloads,target=/downloads" \
    --mount "type=bind,source=$PWD/packages.txt,target=/tmp/package-list.txt,readonly" \
    deb-download:local --distribution ubuntu --release 24.04 --architecture arm64 \
    --package-file /tmp/package-list.txt
```

Use positional package names as an alternative to the file. Pass `--help` to list the downloader options. For openEuler, keep the container's default user because DNF's download-only transaction requires root.

## Targets and output

| Distribution | Release | Architecture names | Example output |
| --- | --- | --- | --- |
| Ubuntu | Version such as `24.04` or codename such as `noble` | `amd64` or `x86_64`, `arm64` or `aarch64` | `downloads/ubuntu-24.04/amd64/` |
| openEuler | Official repository name suffix such as `24.03-LTS-SP3` | `x86_64` or `amd64`, `aarch64` or `arm64` | `downloads/openeuler-24.03-LTS-SP3/aarch64/` |

The Docker image uses Ubuntu 24.04 to run APT and DNF. APT uses the signed Ubuntu release, updates, and security indexes for `main` and `universe`. DNF uses the official openEuler `everything` and `update` repositories and verifies RPM signatures. The target release and architecture must be available on these public mirrors.

Both tools resolve required dependencies against an empty package database. The selected architecture controls which packages are downloaded, so the host can use a different CPU architecture. Repeated runs add or replace package files by filename in the target directory.
