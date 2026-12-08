#Requires -Version 5.1
[CmdletBinding()]
param(
    [string[]] $Packages = @(),
    [string] $OutputDirectory = (Join-Path $PSScriptRoot 'downloads'),
    [ValidateSet('ubuntu', 'openeuler')]
    [string] $Distribution = 'ubuntu',
    [string] $Release,
    [string] $Architecture = 'arm64',
    [string] $PackageFile
)

$ErrorActionPreference = 'Stop'

$downloadArgs = @('--distribution', $Distribution.ToLowerInvariant(), '--architecture', $Architecture)
if ($PSBoundParameters.ContainsKey('Release')) {
    $downloadArgs += @('--release', $Release)
}

$mountArgs = @()
if ($PSBoundParameters.ContainsKey('PackageFile')) {
    $manifest = Get-Item -LiteralPath $PackageFile
    if ($manifest -isnot [IO.FileInfo]) {
        throw "Package list must be a file: $PackageFile"
    }
    $mountArgs = @('--volume', "$($manifest.FullName):/tmp/package-list.txt:ro")
    $downloadArgs += @('--package-file', '/tmp/package-list.txt')
}

$dockerCommand = Get-Command docker.exe -CommandType Application -ErrorAction SilentlyContinue
if ($dockerCommand) {
    $docker = $dockerCommand.Source
} else {
    $docker = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin\docker.exe')
        (Join-Path $env:ProgramFiles 'Docker\Docker\resources\bin\docker.exe')
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
}
if (-not $docker) {
    throw 'Docker CLI was not found. Install Docker Desktop or add docker.exe to PATH.'
}

$outputRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$image = 'deb-download:local'
& $docker build --file (Join-Path $PSScriptRoot 'Dockerfile') --tag $image $PSScriptRoot
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

[IO.Directory]::CreateDirectory($outputRoot) | Out-Null
& $docker run --rm --volume "${outputRoot}:/downloads" @mountArgs $image @downloadArgs -- @Packages
exit $LASTEXITCODE
