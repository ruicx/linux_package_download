# Repository guide

This tool downloads offline Ubuntu `.deb` and openEuler `.rpm` packages with their required dependencies. Start with `README.md` for the supported commands and output layout.

## Entry points

- `download.ps1` is the Windows entry point and supports PowerShell 5.1. It builds the Docker image, mounts the output directory and optional package list, and forwards arguments and exit codes.
- `Dockerfile` provides APT and DNF. Its Bash entry point, `download.sh`, owns target selection, input validation, dependency resolution, and downloads. Keep Bash files in LF format.
- Keep Windows and Docker usage examples in `README.md` aligned with changes to the command-line interface.

## Compatibility

- With no options or package inputs, the downloader targets Ubuntu 18.04 ARM64 and requests `libboost-all-dev`, `libconsole-bridge-dev`, and `libopencv-dev`.
- Accept package names as arguments and through a UTF-8 text file with one package per line. The file reader supports a BOM, Windows line endings, blank lines, and whole-line comments.
- Write packages to `downloads/<distribution>-<release>/<architecture>/` by default. Use the package manager's architecture names in output paths, such as Ubuntu `amd64` and openEuler `x86_64`.
- Resolve dependencies against a temporary, empty package database and use the selected target architecture. Keep repository and package signature checks enabled. openEuler downloads require the container's default root user for DNF.
- Keep generated downloads and archives out of Git.

## Verification

Run the checks that apply to the change.

```bash
git diff --check
bash -n download.sh
docker build -f Dockerfile -t deb-download:local .
docker run --rm deb-download:local --help
```

For changes to repository or architecture selection, download a small package through the affected backend and inspect its architecture with `dpkg-deb -f` or `rpm -qp`. For changes to Windows arguments or package lists, exercise `download.ps1` with a Windows-formatted UTF-8 list and paths containing spaces. Use a temporary output directory for these checks.

## Changes and commits

Keep changes scoped to the request. State assumptions that affect behavior and report the checks run. Write documentation in English by default. Use a commit subject in the form `<Type>: <summary>` with `Feat`, `BugFix`, `Refactor`, or `Doc`. Follow the subject with a blank line and a numbered list of changes.
