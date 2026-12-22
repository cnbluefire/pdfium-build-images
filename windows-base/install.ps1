$ErrorActionPreference = 'Stop'

function Get-MicrosoftInstaller([string]$Url, [string]$Path) {
    curl.exe -fsSL --retry 3 --retry-delay 2 -o $Path $Url
    if ($LASTEXITCODE) { throw "Download failed: $Url" }
    $signature = Get-AuthenticodeSignature $Path
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation,') {
        throw "Unexpected Microsoft signature for $Path"
    }
    Get-FileHash $Path -Algorithm SHA256
}

$vsChannel = if ($env:VS_CHANNEL) { $env:VS_CHANNEL } else { '18' }
$vsYear = if ($env:VS_YEAR) { $env:VS_YEAR } else { '2026' }
$windowsSdkVersion = if ($env:WINDOWS_SDK_VERSION) { $env:WINDOWS_SDK_VERSION } else { '10.0.28000.0' }

$vsInstaller = 'C:\vs_buildtools.exe'
$vsInstallPath = 'C:\BuildTools'
Get-MicrosoftInstaller "https://aka.ms/vs/$vsChannel/stable/vs_buildtools.exe" $vsInstaller
$vsArguments = @(
    '--quiet', '--wait', '--norestart', '--nocache',
    '--installPath', $vsInstallPath,
    '--add', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64'
)
$vsProcess = Start-Process $vsInstaller -ArgumentList $vsArguments -Wait -PassThru
if ($vsProcess.ExitCode -notin 0, 3010) { throw "Build Tools installation returned $($vsProcess.ExitCode)" }
Remove-Item $vsInstaller -Force

$standardVsPath = "C:\Program Files\Microsoft Visual Studio\$vsChannel\BuildTools"
New-Item -ItemType Directory -Force (Split-Path $standardVsPath) | Out-Null
cmd.exe /c mklink /J "$standardVsPath" $vsInstallPath
if ($LASTEXITCODE) { throw 'Unable to create the standard Visual Studio directory link' }

$sdkInstaller = 'C:\winsdksetup.exe'
Get-MicrosoftInstaller 'https://go.microsoft.com/fwlink/?linkid=2370315' $sdkInstaller
$sdkArguments = '/quiet /norestart /features OptionId.DesktopCPPx86 OptionId.DesktopCPPx64 OptionId.WindowsDesktopDebuggers /log C:\winsdk.log'
$sdkProcess = Start-Process $sdkInstaller -ArgumentList $sdkArguments -Wait -PassThru
if ($sdkProcess.ExitCode -notin 0, 3010) {
    Get-Content C:\winsdk.log -Tail 40
    throw "Windows SDK installation returned $($sdkProcess.ExitCode)"
}
Remove-Item $sdkInstaller -Force

$msvcRoot = "$vsInstallPath\VC\Tools\MSVC"
$sdkRoot = 'C:\Program Files (x86)\Windows Kits\10'
if (!(Test-Path $msvcRoot)) { throw 'MSVC was not installed' }
if (!(Test-Path "$sdkRoot\Include\$windowsSdkVersion")) { throw "Windows SDK $windowsSdkVersion was not installed" }
if (!(Test-Path "$sdkRoot\bin\$windowsSdkVersion\x64\rc.exe")) { throw "Windows SDK resource compiler $windowsSdkVersion was not installed" }

New-Item -ItemType Directory -Force C:\tools | Out-Null
$gitArchive = 'C:\mingit.zip'
curl.exe -fsSL --retry 3 --retry-delay 2 -o $gitArchive 'https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.2/MinGit-2.56.1.2-64-bit.zip'
if ($LASTEXITCODE) { throw 'MinGit download failed' }
Expand-Archive $gitArchive C:\tools\mingit -Force
Remove-Item $gitArchive -Force

$pythonInstaller = 'C:\python.exe'
curl.exe -fsSL --retry 3 --retry-delay 2 -o $pythonInstaller 'https://www.python.org/ftp/python/3.11.9/python-3.11.9-amd64.exe'
if ($LASTEXITCODE) { throw 'Bootstrap Python download failed' }
$pythonProcess = Start-Process $pythonInstaller -ArgumentList '/quiet InstallAllUsers=1 PrependPath=0 Include_test=0' -Wait -PassThru
if ($pythonProcess.ExitCode) { throw "Bootstrap Python installation returned $($pythonProcess.ExitCode)" }
Remove-Item $pythonInstaller -Force

$pathEntries = @(
    'C:\Program Files\Python311',
    'C:\Program Files\Python311\Scripts'
)
$gitExecutable = Get-ChildItem C:\tools\mingit -Recurse -File -Filter git.exe | Select-Object -First 1
if (!$gitExecutable) { throw 'MinGit executable was not installed' }
$pathEntries = @($gitExecutable.Directory.FullName) + $pathEntries
$machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
[Environment]::SetEnvironmentVariable('Path', (($pathEntries -join ';') + ';' + $machinePath), 'Machine')

New-Item -ItemType Directory -Force C:\cache, C:\out | Out-Null
Write-Host 'WINDOWS_BASE_IMAGE_OK'
Get-ChildItem $msvcRoot
Get-Item "$sdkRoot\bin\$windowsSdkVersion\x64\rc.exe"
