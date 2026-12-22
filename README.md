# PDFium build images: Windows runner experiments

Run either probe under **Actions → Run workflow**. Both jobs use ephemeral GitHub-hosted Windows runners and read-only repository permissions. No images are published. The floating Microsoft image tags and installer are for capability testing, not reproducible releases.

## Windows container probe

```sh
gh workflow run windows-probe.yml
```

The [first run](https://github.com/cnbluefire/pdfium-build-images/actions/runs/50773282974) built a base and derived image using matching .NET Framework 4.8.1 Server Core images and process isolation. The derived image compiled a C# executable. Two fresh containers verified that the input bind mount rejects writes, the host receives output and a named volume retains the executable across containers within a job.

| Runner | Pull | Job | Derived image (Docker reported) | C: free after | D: free after |
|---|---:|---:|---:|---:|---:|
| windows-2022 | 1m49s | 2m40s | 6.86 GB | 77.9 GiB | 147.0 GiB |
| windows-2025 | 4m42s | 5m27s | 5.96 GB | 18.8 GiB | 219.9 GiB |

Both reported Docker 29.7.2 with `windowsfilter` at `C:\ProgramData\docker` and Compose v2.40.3. The probes use Docker CLI, not Compose. Capacity is a single observation, not a runner guarantee. Check the Docker root drive before building large images; free space on D: does not automatically expand it. Hosted runner volumes do not persist across jobs.

## Windows C++ image probe

```sh
gh workflow run windows-cpp.yml -f toolchain=2026
gh workflow run windows-cpp.yml -f toolchain=2022
```

Both options use `windows-2022` and .NET Framework 4.8 on Server Core LTSC 2022. Microsoft installers run inside Docker, not on the host. The current probe checks the selected SDK, compiles a resource, links it into a native x64 executable with GDI and produces a PDB. A fresh container must find that resource and create and release a GDI device context.

**2026 (default):** The [hosted run](https://github.com/cnbluefire/pdfium-build-images/actions/runs/50775995518) passed in 6m08s with VS 18.0, MSVC 14.52.37025, compiler 19.52.37032 and SDK `10.0.28000.0`. The [standalone SDK installer](https://go.microsoft.com/fwlink/?linkid=2370315) supplied `rc.exe` version `10.0.28000.2270`. Docker reported 9.67 GB for the tools image and 9.69 GB for its test derivative. PDB size: 7,172,096 bytes. Runtime output: `GDI OK; MSVC 195237032`. The VS 18 stable channel can change; this is not a byte-for-byte reconstruction of Chromium's packaged toolchain.

[Successful hosted run](https://github.com/cnbluefire/pdfium-build-images/actions/runs/50774260615): 5m55s on `windows-2022` with 4 logical processors and 16 GiB RAM. Docker reported 5.46 GB for the cached .NET Framework 4.8 runtime, 10 GB for `cpp-base` and 10.1 GB for `cpp-check` (shared layers, not additive). C: free space went from 76.6 to 72.2 GiB. Installed MSVC directory `14.44.35207`, compiler `19.44.35230`, SDK `10.0.26100.0`. The probe found x64 `rc.exe`, produced a 7,090,176-byte PDB and printed `GDI OK; MSVC 194435230`.

These probes establish native container build capability, not compatibility with the complete Chromium toolchain or PDFium/V8. They do not test registry publication.

## PDFium Windows build layers

`windows-base` creates the first snapshot directly from the official Microsoft installers. It installs the VS 18 Build Tools C++ workload, Windows SDK 10.0.28000.0, MinGit and bootstrap Python inside the image build.

`windows-toolchain` is built from that snapshot. It checks out the `depot_tools` revision from PDFium `DEPS`, installs the matching Chromium Python, GN and Ninja CIPD packages, and verifies the PDFium Clang, Rust and Rust Libclang archives by SHA-256.

The `windows-upstream.yml` workflow builds both layers, pulls the toolchain snapshot in a fresh job, downloads only public upstream PDFium and its `DEPS`, and produces `pdfium.dll`, `pdfium.dll.pdb` and the toolchain manifest. The repository checkout is the only workflow source tree. No compatibility-layer source, private patch, license file or private test is included in either Docker build context.

## PDFium branch builds

`pdfium-mainline.yml` is triggered only by creation of a branch named
`pdfium/<40-hex-commit>`. Other branch names do not start a build. The first
job checks out that branch, fetches the requested public PDFium commit, reads
the Windows toolchain and PDFium `DEPS`, and commits the parsed record to the
same branch with `base_image`, `toolchain_image` and `linux_image` empty.

Linux and Windows images are then built and pushed from that staged commit.
Only after both image pipelines succeed does the final job fill all three
image references in `versions/pdfium-mainline.json` and push the second commit
to the same branch. If an image build fails, the branch deliberately retains
the parsed inputs and empty image fields, making the incomplete state visible.
