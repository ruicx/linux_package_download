#!/usr/bin/env bash
# Download Ubuntu or openEuler packages for a specified architecture.
set -euo pipefail

distribution=ubuntu
release=
architecture=arm64
package_file=

options=$(getopt -o h -l help,distribution:,release:,architecture:,package-file: -- "$@")
eval "set -- $options"
while true; do
    case "$1" in
        --distribution) distribution=$2; shift 2 ;;
        --release) release=$2; shift 2 ;;
        --architecture) architecture=$2; shift 2 ;;
        --package-file) package_file=${2:?Missing package file path}; shift 2 ;;
        -h|--help)
            cat <<'EOF'
Usage: download.sh [--distribution ubuntu|openeuler] [--release RELEASE]
                   [--architecture ARCH] [--package-file PATH] [PACKAGE ...]

Defaults to Ubuntu 18.04 ARM64. openEuler requires a release such as 24.03-LTS-SP3.
Architectures include amd64 (x86_64) and arm64 (aarch64).
Package lists use UTF-8 text with one package per line.
EOF
            exit 0
            ;;
        --) shift; break ;;
    esac
done

case "${distribution,,}" in
    ubuntu)
        distribution=ubuntu
        release=${release:-18.04}
        case "$architecture" in
            x86_64) architecture=amd64 ;;
            aarch64) architecture=arm64 ;;
            amd64|arm64|armhf|i386|ppc64el|riscv64|s390x|amd64v3) ;;
            *) printf 'Unsupported Ubuntu architecture: %s\n' "$architecture" >&2; exit 2 ;;
        esac
        read -r version suite < <(awk -F, -v target="$release" '
            NR > 1 {
                split($1, version, " ")
                if (version[1] == target || $3 == target) {
                    print version[1], $3
                    exit
                }
            }
        ' /usr/share/distro-info/ubuntu.csv) || {
            printf 'Unknown Ubuntu release: %s\n' "$release" >&2
            exit 2
        }
        package_pattern='^[a-z0-9][a-z0-9+.-]+(=[0-9][a-zA-Z0-9.+:~-]*)?$'
        extension=deb
        ;;
    openeuler)
        distribution=openeuler
        version=${release#openEuler-}
        if [[ ! $version =~ ^[0-9]{2}\.[0-9]{2}(-LTS(-SP[0-9]+)?)?$ ]]; then
            printf 'Specify an openEuler release such as 24.03-LTS-SP3.\n' >&2
            exit 2
        fi
        case "$architecture" in
            amd64|x86_64) architecture=x86_64 ;;
            arm64|aarch64) architecture=aarch64 ;;
            *) printf 'Unsupported openEuler architecture: %s\n' "$architecture" >&2; exit 2 ;;
        esac
        package_pattern='^[a-zA-Z0-9_][a-zA-Z0-9_.+:~^-]*$'
        extension=rpm
        ;;
    *)
        printf 'Unsupported distribution: %s\n' "$distribution" >&2
        exit 2
        ;;
esac

packages=("$@")
if [[ -n $package_file ]]; then
    if [[ ! -f $package_file || ! -r $package_file ]]; then
        printf 'Cannot read package list: %s\n' "$package_file" >&2
        exit 2
    fi
    initial_count=${#packages[@]}
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line#$'\xef\xbb\xbf'}
        line=${line#"${line%%[![:space:]]*}"}
        line=${line%"${line##*[![:space:]]}"}
        if [[ -n $line && $line != \#* ]]; then
            packages+=("$line")
        fi
    done < "$package_file"
    if (( ${#packages[@]} == initial_count )); then
        printf 'Package list is empty: %s\n' "$package_file" >&2
        exit 2
    fi
elif (( ${#packages[@]} == 0 )); then
    if [[ $distribution != ubuntu ]]; then
        printf 'Specify packages on the command line or with --package-file.\n' >&2
        exit 2
    fi
    packages=(libboost-all-dev libconsole-bridge-dev libopencv-dev)
fi

for package in "${packages[@]}"; do
    if [[ ! $package =~ $package_pattern ]]; then
        printf 'Invalid package specification: %s\n' "$package" >&2
        exit 2
    fi
done

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
output_dir="${DEB_DOWNLOAD_ROOT:-$script_dir/downloads}/$distribution-$version/$architecture"
work_dir=$(mktemp -d)
trap 'rm -rf -- "$work_dir"' EXIT
mkdir -- "$work_dir/packages"

if [[ $distribution == ubuntu ]]; then
    # Let the APT download user traverse this directory when Docker runs as root.
    chmod 0755 "$work_dir"
    mkdir -p -- "$work_dir/apt.conf.d" "$work_dir/preferences.d" \
        "$work_dir/lists/partial" "$work_dir/packages/partial"
    touch -- "$work_dir/status"

    # Resolve dependencies against the target release with an empty package status.
    cat > "$work_dir/apt.conf" <<EOF
Dir::Etc "$work_dir";
Dir::Etc::main "/dev/null";
Dir::State::status "$work_dir/status";
Dir::State::extended_states "$work_dir/extended_states";
Dir::State::lists "$work_dir/lists";
Dir::Cache "$work_dir";
Dir::Cache::archives "$work_dir/packages";
APT::Architecture "$architecture";
APT::Architectures { "$architecture"; };
APT::Update::Error-Mode "any";
Acquire::Languages "none";
Acquire::Retries "3";
Acquire::https::Timeout "30";
EOF

    archive=https://ports.ubuntu.com/ubuntu-ports
    # Ubuntu 26.04 moved arm64 to the main archive.
    if [[ $architecture == amd64 || $architecture == i386 || $architecture == amd64v3 ]] ||
        { [[ $architecture == arm64 ]] && dpkg --compare-versions "$version" ge 26.04; }; then
        archive=https://archive.ubuntu.com/ubuntu
    fi

    for pocket in "$suite" "$suite-updates" "$suite-security"; do
        printf 'deb [arch=%s signed-by=/usr/share/keyrings/ubuntu-archive-keyring.gpg] %s %s main universe\n' \
            "$architecture" "$archive" "$pocket"
    done > "$work_dir/sources.list"

    APT_CONFIG="$work_dir/apt.conf" apt-get update
    APT_CONFIG="$work_dir/apt.conf" apt-get --yes --download-only --no-install-recommends \
        install -- "${packages[@]}"
else
    archive="https://repo.openeuler.org/openEuler-$version"
    mkdir -- "$work_dir/root" "$work_dir/repos"
    for repo in everything update; do
        cat <<EOF
[$repo]
name=openEuler $version $repo
baseurl=$archive/$repo/$architecture/
gpgkey=$archive/OS/$architecture/RPM-GPG-KEY-openEuler
gpgcheck=1
skip_if_unavailable=0
EOF
    done > "$work_dir/repos/openeuler.repo"

    # Resolve against an empty RPM database and check the downloaded signatures.
    dnf --noplugins --installroot="$work_dir/root" --releasever="$version" \
        --forcearch="$architecture" --setopt="reposdir=$work_dir/repos" \
        --setopt=install_weak_deps=False --setopt=multilib_policy=best --assumeyes \
        --downloadonly --downloaddir="$work_dir/packages" install -- "${packages[@]}"
fi

shopt -s nullglob
archives=("$work_dir/packages/"*."$extension")
if (( ${#archives[@]} == 0 )); then
    printf 'No packages were downloaded.\n' >&2
    exit 1
fi
mkdir -p -- "$output_dir"
mv -- "${archives[@]}" "$output_dir/"

printf 'Downloads saved to %s\n' "$output_dir"
