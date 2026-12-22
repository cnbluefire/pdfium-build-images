#!/usr/bin/env python3
"""Install the Linux tools pinned by a public PDFium DEPS revision."""

import argparse
import base64
import concurrent.futures
import hashlib
import json
import re
from pathlib import Path
import subprocess
import tarfile
import urllib.request
import zipfile


def download(url, path, digest=None):
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and (digest is None or hashlib.sha256(path.read_bytes()).hexdigest() == digest):
        return
    command = [
        'aria2c', '--continue=true', '--auto-file-renaming=false', '--allow-overwrite=true',
        '--file-allocation=none', '--max-connection-per-server=8', '--split=8',
        '--min-split-size=1M', '--max-tries=5', '--retry-wait=2', '--connect-timeout=20',
        '--timeout=60', '--console-log-level=warn', '--download-result=hide',
        '--dir=' + str(path.parent), '--out=' + path.name,
    ]
    if digest:
        command.append('--checksum=sha-256=' + digest)
    subprocess.run(command + [url], check=True)


def gitiles(repository, revision, file):
    url = f'https://{repository}/+/{revision}/{file}?format=TEXT'
    with urllib.request.urlopen(url, timeout=60) as response:
        return base64.b64decode(response.read()).decode('utf-8')


def object_info(text, pattern):
    match = re.search(
        rf"'object_name':\s*'([^']*{pattern}[^']*)',\s*'sha256sum':\s*'([0-9a-f]+)'",
        text,
    )
    if not match:
        raise ValueError(f'Missing DEPS object matching {pattern}')
    return match.group(1), match.group(2)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--pdfium-revision', required=True)
    parser.add_argument('--output', type=Path, default=Path('/opt/pdfium-toolchain'))
    args = parser.parse_args()

    pdfium_deps = gitiles('pdfium.googlesource.com/pdfium', args.pdfium_revision, 'DEPS')
    build_revision = re.search(
        r"['\"]build_revision['\"]\s*:\s*['\"]([^'\"]+)", pdfium_deps
    ).group(1)
    build_deps = gitiles('chromium.googlesource.com/chromium/src/build', build_revision, 'DEPS')
    sysroot_gni = gitiles(
        'chromium.googlesource.com/chromium/src/build', build_revision, 'config/sysroot.gni'
    )
    sysroot_name = re.search(
        r'current_cpu == "x64"\)\s*\{\s*sysroot = "\$target_sysroot_dir/([^"/]+)',
        sysroot_gni,
    ).group(1)
    sysroot_match = re.search(
        rf"'linux/{re.escape(sysroot_name)}':\s*\{{.*?'object_name':\s*'([^']+)',\s*"
        rf"'sha256sum':\s*'([0-9a-f]+)'",
        build_deps,
        re.S,
    )
    if not sysroot_match:
        raise ValueError('Missing x64 sysroot entry in build DEPS')
    sysroot_archive, sysroot_sha = sysroot_match.groups()
    clang_archive, clang_sha = object_info(pdfium_deps, r'Linux_x64/clang-llvmorg')
    libclang_archive, libclang_sha = object_info(pdfium_deps, r'Linux_x64/rust-libclang-')
    rust_archive, rust_sha = object_info(pdfium_deps, r'Linux_x64/rust-toolchain-')
    gn_version = re.search(r"['\"]gn_version['\"]\s*:\s*['\"]([^'\"]+)", pdfium_deps).group(1)

    download_root = args.output / 'downloads'
    jobs = [
        ('https://storage.googleapis.com/chromium-browser-clang/' + clang_archive,
         download_root / Path(clang_archive).name, clang_sha),
        ('https://storage.googleapis.com/chrome-linux-sysroot/' + sysroot_archive,
         download_root / Path(sysroot_archive).name, sysroot_sha),
        ('https://storage.googleapis.com/chromium-browser-clang/' + libclang_archive,
         download_root / Path(libclang_archive).name, libclang_sha),
        ('https://storage.googleapis.com/chromium-browser-clang/' + rust_archive,
         download_root / Path(rust_archive).name, rust_sha),
        ('https://chrome-infra-packages.appspot.com/dl/gn/gn/linux-amd64/+/' + gn_version,
         download_root / ('gn-' + gn_version.replace(':', '-') + '.zip'), None),
    ]
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as executor:
        list(executor.map(lambda job: download(*job), jobs))

    pdfium = args.output / 'pdfium'
    with tarfile.open(jobs[0][1]) as archive:
        archive.extractall(pdfium / 'third_party/llvm-build/Release+Asserts', filter='tar')
    with tarfile.open(jobs[1][1]) as archive:
        archive.extractall(pdfium / 'build/linux' / sysroot_name, filter='tar')
    with tarfile.open(jobs[2][1]) as archive:
        archive.extractall(pdfium / 'third_party/llvm-libclang', filter='tar')
    with tarfile.open(jobs[3][1]) as archive:
        archive.extractall(pdfium / 'third_party/rust-toolchain', filter='tar')
    (pdfium / 'buildtools/linux64').mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(jobs[4][1]) as archive:
        archive.extract('gn', pdfium / 'buildtools/linux64')
    (pdfium / 'buildtools/linux64/gn').chmod(0o755)
    (args.output / 'pdfium-revision').write_text(args.pdfium_revision + '\n')
    (args.output / 'toolchain-manifest.json').write_text(json.dumps({
        'pdfium_revision': args.pdfium_revision,
        'build_revision': build_revision,
        'sysroot': sysroot_name,
        'clang_archive': clang_archive,
        'clang_sha256': clang_sha,
        'sysroot_archive': sysroot_archive,
        'sysroot_sha256': sysroot_sha,
        'rust_archive': rust_archive,
        'rust_sha256': rust_sha,
        'rust_libclang_archive': libclang_archive,
        'rust_libclang_sha256': libclang_sha,
        'gn_version': gn_version,
    }, indent=2) + '\n')
    for archive in download_root.glob('*'):
        archive.unlink()


if __name__ == '__main__':
    main()
