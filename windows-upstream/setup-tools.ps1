$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force C:\tools | Out-Null
$gitZip = 'C:\mingit.zip'
curl.exe -fsSL --retry 3 -o $gitZip https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.2/MinGit-2.56.1.2-64-bit.zip
if ($LASTEXITCODE) { throw 'MinGit download failed' }
Expand-Archive $gitZip C:\tools\mingit -Force
Remove-Item $gitZip
$python = 'C:\python.exe'
curl.exe -fsSL --retry 3 -o $python https://www.python.org/ftp/python/3.11.9/python-3.11.9-amd64.exe
if ($LASTEXITCODE) { throw 'Python download failed' }
$process = Start-Process $python -ArgumentList '/quiet InstallAllUsers=1 PrependPath=0 Include_test=0' -Wait -PassThru
if ($process.ExitCode) { throw "Python installation returned $($process.ExitCode)" }
Remove-Item $python
$env:Path = 'C:\tools\mingit\cmd;C:\Program Files\Python311;C:\Program Files\Python311\Scripts;' + $env:Path
[Environment]::SetEnvironmentVariable('Path', $env:Path, 'Machine')
git.exe clone --depth=1 https://chromium.googlesource.com/chromium/tools/depot_tools.git C:\depot_tools
if ($LASTEXITCODE) { throw 'depot_tools clone failed' }
[Environment]::SetEnvironmentVariable('Path', 'C:\depot_tools;' + $env:Path, 'Machine')
New-Item -ItemType Directory -Force C:\cache, C:\work, C:\out | Out-Null
