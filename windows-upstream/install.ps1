$ErrorActionPreference = 'Stop'
$installer = 'C:\vs_buildtools.exe'
curl.exe -fsSL --retry 3 -o $installer https://aka.ms/vs/18/stable/vs_buildtools.exe
if ($LASTEXITCODE) { throw 'Visual Studio bootstrapper download failed' }
$signature = Get-AuthenticodeSignature $installer
if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation,') { throw 'Unexpected Visual Studio signature' }
$components = @('--quiet', '--wait', '--norestart', '--nocache', '--installPath', 'C:\BuildTools', '--add', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64')
$process = Start-Process $installer -ArgumentList $components -Wait -PassThru
if ($process.ExitCode -notin 0,3010) { throw "Visual Studio installation returned $($process.ExitCode)" }
Remove-Item $installer
$sdk = 'C:\winsdksetup.exe'
curl.exe -fsSL --retry 3 -o $sdk https://go.microsoft.com/fwlink/?linkid=2370315
if ($LASTEXITCODE) { throw 'Windows SDK download failed' }
$signature = Get-AuthenticodeSignature $sdk
if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation,') { throw 'Unexpected Windows SDK signature' }
$process = Start-Process $sdk -ArgumentList '/quiet /norestart /features OptionId.DesktopCPPx86 OptionId.DesktopCPPx64 /log C:\sdk.log' -Wait -PassThru
if ($process.ExitCode -notin 0,3010) { Get-Content C:\sdk.log -Tail 30; throw "Windows SDK installation returned $($process.ExitCode)" }
Remove-Item $sdk
if (!(Test-Path 'C:\Program Files (x86)\Windows Kits\10\Include\10.0.28000.0')) { throw 'SDK 28000 was not installed' }
