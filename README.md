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
gh workflow run windows-cpp.yml
```

This separate experiment uses the previous Windows native baseline (Build Tools 2022 and Windows SDK 26100), not the current Chromium defaults. The build uses the Microsoft installer inside a Windows container, not the host's Visual Studio installation. The derived image must compile and link an x64 executable with GDI and produce a PDB. A fresh container must run that executable and create and release a GDI device context.

[Successful hosted run](https://github.com/cnbluefire/pdfium-build-images/actions/runs/50774260615): 5m55s on `windows-2022` with 4 logical processors and 16 GiB RAM. Docker reported 5.46 GB for the cached .NET Framework 4.8 runtime, 10 GB for `cpp-base` and 10.1 GB for `cpp-check` (shared layers, not additive). C: free space went from 76.6 to 72.2 GiB. Installed MSVC directory `14.44.35207`, compiler `19.44.35230`, SDK `10.0.26100.0`. The probe found x64 `rc.exe`, produced a 7,090,176-byte PDB and printed `GDI OK; MSVC 194435230`.

These probes establish native container build capability, not compatibility with VS 2026, SDK 28000, the complete Chromium toolchain or PDFium/V8. They do not test registry publication.
