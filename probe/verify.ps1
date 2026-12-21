param([int]$Round)
$ErrorActionPreference = 'Stop'
if (!(Test-Path C:\input\Hello.cs)) { throw 'Missing source' }
try {
    [IO.File]::WriteAllText('C:\input\unexpected.txt', 'unexpected')
    throw 'Input mount was writable'
} catch [UnauthorizedAccessException] {
    Write-Host 'Read-only input confirmed'
}
if ($Round -eq 1) {
    Copy-Item C:\tools\hello.exe C:\cache\hello.exe
}
$message = & C:\cache\hello.exe $Round
if ($LASTEXITCODE -or $message -ne "probe-$Round") { throw 'Program failed' }
Set-Content C:\output\result.txt $message -Encoding ascii
Write-Host $message
