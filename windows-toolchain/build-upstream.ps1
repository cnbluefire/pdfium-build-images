param(
    [Parameter(Mandatory = $true)]
    [string]$PdfiumRevision,
    [string]$Output = 'C:\out'
)

$ErrorActionPreference = 'Stop'
$env:Path = 'C:\pdfium-toolchain\bin;C:\pdfium-toolchain\python;C:\pdfium-toolchain\clang\bin;C:\pdfium-toolchain\rust\bin;C:\depot_tools;C:\tools\mingit\cmd;C:\Program Files\Python311;C:\Program Files\Python311\Scripts;' + $env:Path
$gitExecutable = Get-ChildItem C:\tools\mingit -Recurse -File -Filter git.exe | Select-Object -First 1
if (!$gitExecutable) { throw 'MinGit executable was not found in the toolchain image' }
$env:Path = "$($gitExecutable.Directory.FullName);$env:Path"
$env:DEPOT_TOOLS_UPDATE = '0'
$env:DEPOT_TOOLS_WIN_TOOLCHAIN = '0'
$vsYear = if ($env:VS_YEAR) { $env:VS_YEAR } else { '2026' }
$vsChannel = if ($env:VS_CHANNEL) { $env:VS_CHANNEL } else { '18' }
[Environment]::SetEnvironmentVariable(
    "vs${vsYear}_install",
    "C:\Program Files\Microsoft Visual Studio\$vsChannel\BuildTools",
    'Process'
)
$source = 'C:\work\pdfium'

New-Item -ItemType Directory -Force C:\work, C:\cache, $Output | Out-Null
Set-Location C:\work
if (!(Test-Path C:\work\.gclient)) {
    @'
solutions = [
  {
    "name": "pdfium",
    "url": "https://pdfium.googlesource.com/pdfium.git",
    "managed": False,
    "custom_vars": {
      "checkout_configuration": "default"
    }
  }
]
target_os = [ "win" ]
target_os_only = True
'@ | Set-Content -Encoding ascii C:\work\.gclient
}

if (!(Test-Path "$source\.git")) {
    gclient.bat sync --revision "pdfium@$PdfiumRevision" --no-history --delete_unversioned_trees
} else {
    git.exe -C $source fetch --no-tags origin $PdfiumRevision
    git.exe -C $source checkout --force $PdfiumRevision
    gclient.bat sync --revision "pdfium@$PdfiumRevision" --no-history --delete_unversioned_trees
}
if ($LASTEXITCODE) { throw 'PDFium and DEPS sync failed' }
gclient.bat runhooks
if ($LASTEXITCODE) { throw 'PDFium hooks failed' }

$argsPath = 'C:\work\out\args.gn'
New-Item -ItemType Directory -Force C:\work\out | Out-Null
@'
is_debug = false
target_os = "win"
target_cpu = "x64"
is_component_build = true
use_clang_modules = false
pdf_is_standalone = true
pdf_enable_v8 = true
pdf_enable_xfa = false
enable_rust = true
v8_enable_lite_mode = true
v8_monolithic = false
v8_monolithic_for_shared_library = false
v8_use_external_startup_data = false
icu_use_data_file = false
symbol_level = 1
v8_symbol_level = 0
treat_warnings_as_errors = false
'@ | Set-Content -Encoding ascii $argsPath

$gn = 'C:\pdfium-toolchain\bin\gn.exe'
$ninja = 'C:\pdfium-toolchain\bin\ninja.exe'
& $gn gen C:\work\out "--root=$source"
if ($LASTEXITCODE) { throw 'GN generation failed' }
& $ninja -C C:\work\out pdfium
if ($LASTEXITCODE) { throw 'PDFium build failed' }

$dll = Get-ChildItem C:\work\out -Filter pdfium.dll -Recurse | Select-Object -First 1
$pdb = Get-ChildItem C:\work\out -Filter pdfium.dll.pdb -Recurse | Select-Object -First 1
if (!$dll -or !$pdb) { throw 'PDFium DLL or PDB was not produced' }
Copy-Item $dll.FullName (Join-Path $Output 'pdfium.dll') -Force
Copy-Item $pdb.FullName (Join-Path $Output 'pdfium.dll.pdb') -Force
Copy-Item C:\pdfium-toolchain\manifest.json (Join-Path $Output 'toolchain-manifest.json') -Force
Get-FileHash (Join-Path $Output 'pdfium.dll'), (Join-Path $Output 'pdfium.dll.pdb')
Write-Host "UPSTREAM_PDFIUM_BUILD_OK $PdfiumRevision"
