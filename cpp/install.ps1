$ErrorActionPreference = 'Stop'
$installer = 'C:\vs_buildtools.exe'
curl.exe -fsSL --retry 3 -o $installer https://aka.ms/vs/17/release/vs_buildtools.exe
if ($LASTEXITCODE) { throw 'Bootstrapper download failed' }
$signature = Get-AuthenticodeSignature $installer
if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation,') {
    throw "Unexpected bootstrapper signature: $($signature.Status)"
}
$components = @('--quiet', '--wait', '--norestart', '--nocache', '--installPath', 'C:\BuildTools',
    '--add', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
    '--add', 'Microsoft.VisualStudio.Component.Windows11SDK.26100')
$process = Start-Process $installer -ArgumentList $components -Wait -PassThru
if ($process.ExitCode -notin 0,3010) {
    Get-ChildItem "$env:TEMP\dd_*_errors.log" | ForEach-Object { Get-Content $_ -Tail 15 }
    throw "Build Tools installation returned $($process.ExitCode)"
}
Remove-Item $installer
Get-ChildItem C:\BuildTools\VC\Tools\MSVC
Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\Include'
