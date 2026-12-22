#!/usr/bin/env python3
"""Read the public PDFium mainline toolchain inputs used by the Windows images."""

import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path


def scalar(text, name):
    pattern = rf"['\"]{re.escape(name)}['\"]\s*:\s*(?:Str\(\s*)?['\"]([^'\"]+)['\"]"
    match = re.search(pattern, text)
    if not match:
        raise ValueError(f"Missing DEPS value: {name}")
    return match.group(1)


def gcs_object(text, pattern):
    match = re.search(
        rf"'object_name':\s*'([^']*{pattern}[^']*)'\s*,\s*"
        rf"'sha256sum':\s*'([0-9a-f]+)'",
        text,
    )
    if not match:
        raise ValueError(f"Missing Windows GCS object: {pattern}")
    return {"archive": match.group(1), "sha256": match.group(2)}


def read_vs_toolchain(source):
    toolchain_path = source / "vs_toolchain.py"
    if not toolchain_path.exists():
        toolchain_path = source / "build" / "vs_toolchain.py"
    setup_path = source / "toolchain" / "win" / "setup_toolchain.py"
    if not setup_path.exists():
        setup_path = source / "build" / "toolchain" / "win" / "setup_toolchain.py"
    text = toolchain_path.read_text(encoding="utf-8")
    sdk = re.search(r"^SDK_VERSION\s*=\s*['\"]([^'\"]+)", text, re.MULTILINE)
    version = re.search(
        r"\('([0-9]{4})',\s*'([0-9]+(?:\.[0-9]+)?)'\)", text
    )
    if not sdk or not version:
        raise ValueError("Unable to read Windows toolchain version")
    return {
        "vs_year": version.group(1),
        "vs_channel": version.group(2).split(".", 1)[0],
        "windows_sdk_version": sdk.group(1),
        "vs_toolchain_sha256": hashlib.sha256(text.encode()).hexdigest(),
        "setup_toolchain_sha256": hashlib.sha256(
            setup_path.read_bytes()
        ).hexdigest(),
    }


def mainline_state(source, build_source, revision):
    deps = (source / "DEPS").read_text(encoding="utf-8")
    clang = gcs_object(deps, r"Win/clang-")
    rust = gcs_object(deps, r"Win/rust-toolchain-")
    rust_libclang = gcs_object(deps, r"Win/rust-libclang-")
    toolchain = {
        "depot_tools_revision": scalar(deps, "depot_tools_revision"),
        "gn_version": scalar(deps, "gn_version"),
        "ninja_version": scalar(deps, "ninja_version"),
        "cpython3_version": scalar(deps, "cpython3_version"),
        "clang_archive": clang["archive"],
        "clang_sha256": clang["sha256"],
        "rust_archive": rust["archive"],
        "rust_sha256": rust["sha256"],
        "rust_libclang_archive": rust_libclang["archive"],
        "rust_libclang_sha256": rust_libclang["sha256"],
    }
    base = read_vs_toolchain(build_source)
    fingerprint_input = {"base": base, "toolchain": toolchain}
    fingerprint = hashlib.sha256(
        json.dumps(fingerprint_input, sort_keys=True, separators=(",", ":")).encode()
    ).hexdigest()
    return {
        "schema": 1,
        "pdfium_revision": revision,
        "build_revision": scalar(deps, "build_revision"),
        "v8_revision": scalar(deps, "v8_revision"),
        "toolchain_fingerprint": fingerprint,
        "base": base,
        "toolchain": toolchain,
    }


def git_revision(source):
    return subprocess.check_output(
        ["git", "-C", str(source), "rev-parse", "HEAD"], text=True
    ).strip()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--build-source", type=Path, required=True)
    parser.add_argument("--current-record", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--manifest-output", type=Path, required=True)
    parser.add_argument("--force-rebuild", action="store_true")
    args = parser.parse_args()

    revision = git_revision(args.source)
    state = mainline_state(args.source, args.build_source, revision)
    current = {}
    if args.current_record.exists():
        current = json.loads(args.current_record.read_text(encoding="utf-8"))
    changed = args.force_rebuild or (
        current.get("toolchain_fingerprint") != state["toolchain_fingerprint"]
    )
    state["toolchain_changed"] = changed
    state["previous_pdfium_revision"] = current.get("pdfium_revision")
    state["base_image"] = current.get("base_image", "")
    state["toolchain_image"] = current.get("toolchain_image", "")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")
    args.manifest_output.write_text(
        json.dumps(state["toolchain"], indent=2) + "\n", encoding="utf-8"
    )
    print(f"pdfium_revision={revision}")
    print(f"toolchain_changed={'true' if changed else 'false'}")
    print(f"toolchain_fingerprint={state['toolchain_fingerprint']}")
    print(f"vs_channel={state['base']['vs_channel']}")
    print(f"vs_year={state['base']['vs_year']}")
    print(f"windows_sdk_version={state['base']['windows_sdk_version']}")
    print(
        "base_tag=vs{}-sdk{}-pdfium-{}-tc-{}".format(
            state["base"]["vs_channel"],
            state["base"]["windows_sdk_version"].replace(".", ""),
            revision[:12],
            state["toolchain_fingerprint"][:12],
        )
    )
    print(
        f"toolchain_tag=deps-{state['toolchain_fingerprint'][:12]}-pdfium-{revision[:12]}"
    )


if __name__ == "__main__":
    main()
