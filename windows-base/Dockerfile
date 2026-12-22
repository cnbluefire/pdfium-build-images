# escape=`
FROM mcr.microsoft.com/dotnet/framework/runtime:4.8-windowsservercore-ltsc2022

ARG VS_CHANNEL=18
ARG VS_YEAR=2026
ARG WINDOWS_SDK_VERSION=10.0.28000.0
ENV VS_CHANNEL=${VS_CHANNEL}
ENV VS_YEAR=${VS_YEAR}
ENV WINDOWS_SDK_VERSION=${WINDOWS_SDK_VERSION}

COPY install.ps1 C:/install.ps1
RUN powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\install.ps1

WORKDIR C:/work
