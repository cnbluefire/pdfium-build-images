param(
    [string]$PdfiumRevision = '2be387ab2df44893ceeafda0a692c20c48bad941'
)
$ErrorActionPreference = 'Stop'
$env:Path = 'C:\depot_tools;C:\tools\mingit\cmd;C:\Program Files\Python311;C:\Program Files\Python311\Scripts;C:\BuildTools\VC\Tools\Llvm\x64\bin;' + $env:Path
$source = 'C:\work\pdfium'
Set-Location C:\work
if (!(Test-Path "$source\.git")) {
    gclient.bat config --name=pdfium https://pdfium.googlesource.com/pdfium.git
    gclient.bat sync --revision "pdfium@$PdfiumRevision" --no-history --delete_unversioned_trees
    if ($LASTEXITCODE) { throw 'PDFium and DEPS sync failed' }
} else {
    git.exe -C $source fetch --no-tags origin $PdfiumRevision
    git.exe -C $source checkout --force $PdfiumRevision
    gclient.bat sync --revision "pdfium@$PdfiumRevision" --no-history --delete_unversioned_trees
    if ($LASTEXITCODE) { throw 'DEPS sync failed' }
}
gclient.bat runhooks
if ($LASTEXITCODE) { throw 'DEPS hooks failed' }
$argsPath = 'C:\work\args.gn'
@'
is_debug = false
target_os = "win"
target_cpu = "x64"
is_component_build = true
pdf_is_standalone = true
pdf_enable_v8 = true
pdf_enable_xfa = false
v8_enable_lite_mode = true
v8_monolithic = true
v8_monolithic_for_shared_library = true
v8_use_external_startup_data = false
icu_use_data_file = false
symbol_level = 0
v8_symbol_level = 0
treat_warnings_as_errors = false
'@ | Set-Content -Encoding ascii $argsPath
$gnArgs = (Get-Content $argsPath -Raw).Trim()
gn.bat gen C:\work\out --root=$source --args=$gnArgs
if ($LASTEXITCODE) { throw 'GN generation failed' }
ninja.exe -C C:\work\out pdfium
if ($LASTEXITCODE) { throw 'PDFium build failed' }
$dll = Get-ChildItem C:\work\out -Filter pdfium.dll -Recurse | Select-Object -First 1
$pdb = Get-ChildItem C:\work\out -Filter pdfium.dll.pdb -Recurse | Select-Object -First 1
if (!$dll -or !$pdb) { throw 'PDFium DLL or PDB was not produced' }
Copy-Item $dll.FullName C:\out\pdfium.dll -Force
Copy-Item $pdb.FullName C:\out\pdfium.dll.pdb -Force
Get-FileHash C:\out\pdfium.dll, C:\out\pdfium.dll.pdb
Write-Host "UPSTREAM_PDFIUM_BUILD_OK $PdfiumRevision"
