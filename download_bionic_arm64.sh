#!/usr/bin/env bash
# Download Bionic ARM64 packages in the container or on an Ubuntu host.
set -euo pipefail

if (( $# == 0 )); then
    set -- libboost-all-dev libconsole-bridge-dev libopencv-dev
fi

for package in "$@"; do
    if [[ ! $package =~ ^[a-z0-9][a-z0-9+.-]+(=[0-9][a-zA-Z0-9.+:~-]*)?$ ]]; then
        printf 'Invalid package specification: %s\n' "$package" >&2
        exit 2
    fi
done

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
output_dir="${DEB_DOWNLOAD_ROOT:-$script_dir/downloads}/ubuntu-18.04/arm64"
mkdir -p -- "$output_dir"

apt_root=$(mktemp -d)
trap 'rm -rf -- "$apt_root"' EXIT
# Let the APT download user traverse this directory when Docker runs as root.
chmod 0755 "$apt_root"
mkdir -p -- "$apt_root/apt.conf.d" "$apt_root/preferences.d" \
    "$apt_root/lists/partial" "$apt_root/archives/partial"
touch -- "$apt_root/status"

# Resolve dependencies against Bionic ARM64 with an empty installed-package list.
cat > "$apt_root/apt.conf" <<EOF
Dir::Etc "$apt_root";
Dir::Etc::main "/dev/null";
Dir::State::status "$apt_root/status";
Dir::State::extended_states "$apt_root/extended_states";
Dir::State::lists "$apt_root/lists";
Dir::Cache "$apt_root";
Dir::Cache::archives "$apt_root/archives";
APT::Architecture "arm64";
APT::Architectures { "arm64"; };
APT::Update::Error-Mode "any";
Acquire::Languages "none";
Acquire::Retries "3";
Acquire::https::Timeout "30";
EOF

for suite in bionic bionic-updates bionic-security; do
    printf 'deb [arch=arm64 signed-by=/usr/share/keyrings/ubuntu-archive-keyring.gpg] https://ports.ubuntu.com/ubuntu-ports %s main universe\n' "$suite"
done > "$apt_root/sources.list"

APT_CONFIG="$apt_root/apt.conf" apt-get update
APT_CONFIG="$apt_root/apt.conf" apt-get --yes --download-only --no-install-recommends install -- "$@"
mv -- "$apt_root/archives/"*.deb "$output_dir/"

printf 'Downloads saved to %s\n' "$output_dir"
