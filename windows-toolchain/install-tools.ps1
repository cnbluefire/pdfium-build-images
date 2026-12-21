$ErrorActionPreference = 'Stop'
$manifest = Get-Content C:\toolchain-manifest.json -Raw | ConvertFrom-Json
$gitHome = 'C:\tools\mingit'
$gitCommand = Get-ChildItem $gitHome -Recurse -File -Filter git.exe |
    Where-Object { $_.Directory.Name -eq 'cmd' } |
    Select-Object -First 1
if ($gitCommand -and $gitCommand.Directory.Parent.FullName -ne $gitHome) {
    $nestedGitHome = $gitCommand.Directory.Parent.FullName
    Get-ChildItem $nestedGitHome -Force | Move-Item -Destination $gitHome -Force
    Remove-Item $nestedGitHome -Recurse -Force
}
$gitExecutable = Get-ChildItem $gitHome -Recurse -File -Filter git.exe |
    Where-Object { $_.Directory.Name -eq 'cmd' } |
    Select-Object -First 1
if (!$gitExecutable) { throw 'MinGit executable was not found in the base image' }
$env:Path = "$($gitExecutable.Directory.FullName);$gitHome\usr\bin;$env:Path"
$env:DEPOT_TOOLS_UPDATE = '0'

function Download-Verified([string]$Url, [string]$Path, [string]$Sha256) {
    curl.exe -fsSL --retry 3 --retry-delay 2 -o $Path $Url
    if ($LASTEXITCODE) { throw "Download failed: $Url" }
    $actual = (Get-FileHash $Path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $Sha256.ToLowerInvariant()) { throw "SHA-256 mismatch for $Path" }
}

function Extract-ToolArchive([string]$Archive, [string]$Destination, [string]$Probe) {
    $staging = Join-Path $env:TEMP ([Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force $staging, $Destination | Out-Null
    $extractor = Join-Path $env:TEMP 'extract_tar_xz.py'
    @'
import lzma
import sys
import tarfile

with lzma.open(sys.argv[1]) as compressed:
    with tarfile.open(fileobj=compressed, mode='r:') as archive:
        archive.extractall(sys.argv[2])
'@ | Set-Content -Encoding ascii $extractor
    & 'C:\Program Files\Python311\python.exe' $extractor $Archive $staging
    if ($LASTEXITCODE) { throw "Unable to extract $Archive" }
    Remove-Item $extractor -Force
    $probeFile = Get-ChildItem $staging -Recurse -File -Filter $Probe | Select-Object -First 1
    if (!$probeFile) { throw "Archive $Archive does not contain $Probe" }
    $toolRoot = $probeFile.Directory.Parent.FullName
    Get-ChildItem $toolRoot -Force | Move-Item -Destination $Destination -Force
    Remove-Item $staging -Recurse -Force
}

New-Item -ItemType Directory -Force C:\pdfium-toolchain\bin, C:\pdfium-toolchain\python, C:\pdfium-toolchain\clang, C:\pdfium-toolchain\rust, C:\pdfium-toolchain\rust-libclang | Out-Null

$depotTools = 'C:\depot_tools'
git.exe clone --filter=blob:none https://chromium.googlesource.com/chromium/tools/depot_tools.git $depotTools
if ($LASTEXITCODE) { throw 'depot_tools clone failed' }
git.exe -C $depotTools fetch --depth=1 origin $manifest.depot_tools_revision
if ($LASTEXITCODE) { throw 'depot_tools revision fetch failed' }
git.exe -C $depotTools checkout --force $manifest.depot_tools_revision
if ($LASTEXITCODE) { throw 'depot_tools revision checkout failed' }

$cipdEnsure = @(
    "gn/gn/windows-amd64 $($manifest.gn_version)",
    "infra/3pp/tools/ninja/windows-amd64 $($manifest.ninja_version)"
)
$cipdEnsurePath = 'C:\toolchain-ensure.txt'
$cipdEnsure | Set-Content -Encoding ascii $cipdEnsurePath
& "$depotTools\cipd.bat" ensure -root C:\pdfium-toolchain\bin -ensure-file $cipdEnsurePath
if ($LASTEXITCODE) { throw 'GN/Ninja CIPD installation failed' }
Remove-Item $cipdEnsurePath -Force

"infra/3pp/tools/cpython3/windows-amd64 $($manifest.cpython3_version)" | Set-Content -Encoding ascii $cipdEnsurePath
& "$depotTools\cipd.bat" ensure -root C:\pdfium-toolchain\python -ensure-file $cipdEnsurePath
if ($LASTEXITCODE) { throw 'Chromium Python CIPD installation failed' }
Remove-Item $cipdEnsurePath -Force

$clangArchive = 'C:\clang.tar.xz'
Download-Verified "https://storage.googleapis.com/chromium-browser-clang/$($manifest.clang_archive)" $clangArchive $manifest.clang_sha256
Extract-ToolArchive $clangArchive 'C:\pdfium-toolchain\clang' 'clang-cl.exe'
Remove-Item $clangArchive -Force

$rustArchive = 'C:\rust.tar.xz'
Download-Verified "https://storage.googleapis.com/chromium-browser-clang/$($manifest.rust_archive)" $rustArchive $manifest.rust_sha256
Extract-ToolArchive $rustArchive 'C:\pdfium-toolchain\rust' 'rustc.exe'
Remove-Item $rustArchive -Force

$libclangArchive = 'C:\rust-libclang.tar.xz'
Download-Verified "https://storage.googleapis.com/chromium-browser-clang/$($manifest.rust_libclang_archive)" $libclangArchive $manifest.rust_libclang_sha256
Extract-ToolArchive $libclangArchive 'C:\pdfium-toolchain\rust-libclang' 'libclang.dll'
Remove-Item $libclangArchive -Force

Copy-Item C:\toolchain-manifest.json C:\pdfium-toolchain\manifest.json -Force
$chromiumPython = Get-ChildItem C:\pdfium-toolchain\python -Recurse -File |
    Where-Object { $_.Name -in @('python.exe', 'python3.exe') } |
    Select-Object -First 1
if (!$chromiumPython) { throw 'Chromium Python executable was not installed' }
$pythonCommand = "@echo off`r`n`"$($chromiumPython.FullName)`" %*`r`n"
$pythonCommand | Set-Content -Encoding ascii C:\pdfium-toolchain\bin\python.cmd
$pythonCommand | Set-Content -Encoding ascii C:\pdfium-toolchain\bin\python3.cmd
Write-Host 'WINDOWS_TOOLCHAIN_IMAGE_OK'
& C:\pdfium-toolchain\bin\gn.exe --version
& C:\pdfium-toolchain\bin\ninja.exe --version
& $chromiumPython.FullName --version
