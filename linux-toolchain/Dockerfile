FROM ubuntu:24.04

ARG PDFIUM_REVISION
ENV DEPOT_TOOLS_UPDATE=0 \
    VPYTHON_BYPASS="manually managed python not supported by chrome operations" \
    PDFIUM_TOOLCHAIN_ROOT=/opt/pdfium-toolchain

RUN test -n "$PDFIUM_REVISION"
RUN apt-get update && apt-get install -y --no-install-recommends \
    aria2 binutils ca-certificates curl file git g++ make ninja-build patch pkg-config \
    python3 rsync xz-utils zip unzip \
    && rm -rf /var/lib/apt/lists/*

COPY fetch-linux-toolchain.py /usr/local/bin/fetch-linux-toolchain.py
RUN python3 /usr/local/bin/fetch-linux-toolchain.py \
    --pdfium-revision "$PDFIUM_REVISION" \
    --output "$PDFIUM_TOOLCHAIN_ROOT"

ENV PATH="$PDFIUM_TOOLCHAIN_ROOT/pdfium/buildtools/linux64:$PDFIUM_TOOLCHAIN_ROOT/pdfium/third_party/llvm-build/Release+Asserts/bin:$PATH"
