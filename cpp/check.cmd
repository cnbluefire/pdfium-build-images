@echo off
set "SDK=10.0.26100.0"
if "%VS_YEAR%"=="2026" set "SDK=10.0.28000.0"
call C:\BuildTools\VC\Auxiliary\Build\vcvarsall.bat amd64 %SDK% || exit /b 1
echo VS=%VisualStudioVersion% VC=%VCToolsVersion% SDK=%WindowsSDKVersion%
if "%VS_YEAR%"=="2026" if not "%VisualStudioVersion%"=="18.0" exit /b 1
if not "%WindowsSDKVersion%"=="%SDK%\" exit /b 1
where rc.exe || exit /b 1
rc.exe /nologo check.rc || exit /b 1
cl.exe /EHsc /MT /Zi check.cpp check.res gdi32.lib /link /DEBUG:FULL /PDB:check.pdb || exit /b 1
dir check.pdb || exit /b 1
