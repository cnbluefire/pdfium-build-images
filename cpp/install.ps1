$ErrorActionPreference = 'Stop'
function Get-MicrosoftInstaller($Url, $Path) {
    curl.exe -fsSL --retry 3 -o $Path $Url
    if ($LASTEXITCODE) { throw "Download failed: $Path" }
    $signature = Get-AuthenticodeSignature $Path
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation,') {
        throw "Unexpected signature for $Path ($($signature.Status))"
    }
    Get-FileHash $Path
}
$installer = 'C:\vs_buildtools.exe'
$components = @('--quiet', '--wait', '--norestart', '--nocache', '--installPath', 'C:\BuildTools',
    '--add', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64')
switch ($env:VS_YEAR) {
    '2022' {
        Get-MicrosoftInstaller 'https://aka.ms/vs/17/release/vs_buildtools.exe' $installer
        $components += '--add', 'Microsoft.VisualStudio.Component.Windows11SDK.26100'
    }
    '2026' {
        Get-MicrosoftInstaller 'https://aka.ms/vs/18/stable/vs_buildtools.exe' $installer
    }
    default { throw 'Unsupported VS_YEAR' }
}
$process = Start-Process $installer -ArgumentList $components -Wait -PassThru
if ($process.ExitCode -notin 0,3010) {
    Get-ChildItem "$env:TEMP\dd_*_errors.log" | ForEach-Object { Get-Content $_ -Tail 15 }
    throw "Build Tools installation returned $($process.ExitCode)"
}
Remove-Item $installer
Get-ChildItem C:\BuildTools\VC\Tools\MSVC
if ($env:VS_YEAR -eq '2026') {
    $setup = 'C:\winsdksetup.exe'
    Get-MicrosoftInstaller 'https://go.microsoft.com/fwlink/?linkid=2370315' $setup
    $options = '/quiet /norestart /features OptionId.DesktopCPPx86 OptionId.DesktopCPPx64 /log C:\sdk.log'
    $sdk = Start-Process $setup -ArgumentList $options -Wait -PassThru
    if ($sdk.ExitCode -notin 0,3010) {
        Get-Content C:\sdk.log -Tail 18
        throw "SDK installation returned $($sdk.ExitCode)"
    }
    Remove-Item $setup
    $resourceCompiler = Get-Item 'C:\Program Files (x86)\Windows Kits\10\bin\10.0.28000.0\x64\rc.exe'
    Write-Host "SDK RC version: $($resourceCompiler.VersionInfo.FileVersion)"
}
Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\Include'
