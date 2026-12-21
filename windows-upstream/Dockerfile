# escape=`
FROM mcr.microsoft.com/dotnet/framework/runtime:4.8-windowsservercore-ltsc2022
COPY install.ps1 C:/install.ps1
RUN powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\install.ps1
COPY setup-tools.ps1 C:/setup-tools.ps1
RUN powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\setup-tools.ps1
COPY build-upstream.ps1 C:/build-upstream.ps1
WORKDIR C:\work
ENTRYPOINT ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:\build-upstream.ps1"]
