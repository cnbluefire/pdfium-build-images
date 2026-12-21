# escape=`
FROM mcr.microsoft.com/dotnet/framework/runtime:4.8-windowsservercore-ltsc2022

ARG VS_CHANNEL=18
ENV VS_CHANNEL=${VS_CHANNEL}

COPY install.ps1 C:/install.ps1
RUN powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\install.ps1

WORKDIR C:\work
