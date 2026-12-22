# escape=`
ARG BASE_IMAGE
FROM ${BASE_IMAGE}

ARG VS_CHANNEL=18
ARG VS_YEAR=2026
ENV VS_CHANNEL=${VS_CHANNEL}
ENV VS_YEAR=${VS_YEAR}

COPY toolchain-manifest.json C:/toolchain-manifest.json
COPY install-tools.ps1 C:/install-tools.ps1
RUN powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\install-tools.ps1
COPY build-upstream.ps1 C:/build-upstream.ps1

ENV PATH="C:\Windows\System32\WindowsPowerShell\v1.0;C:\Windows\System32;C:\Windows;C:\pdfium-toolchain\bin;C:\pdfium-toolchain\python;C:\depot_tools;C:\tools\mingit\cmd;C:\Program Files\Python311;C:\Program Files\Python311\Scripts;C:\Program Files\Microsoft Visual Studio\${VS_CHANNEL}\BuildTools\VC\Tools\Llvm\x64\bin"

WORKDIR C:/work
ENTRYPOINT ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:/build-upstream.ps1"]
