#!/usr/bin/env python3
"""Uploads built Android APKs and merges releases/<channel>/manifest.json in Cloudflare R2."""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

APP_META = {
    "magique-pos": {
        "name": "Magique POS",
        "packageId": "com.magiquegroup.pos",
        "roles": ["Cashier / Bar Attendant", "Bar Operations Manager", "Kitchen / Bar Display"],
        "minAndroidSdk": 21,
    },
    "magique-ops": {
        "name": "Magique Field Ops",
        "packageId": "com.magiquegroup.ops",
        "roles": ["Technician", "Asset Store Keeper", "Inventory Auditor"],
        "minAndroidSdk": 21,
    },
    "magique-client": {
        "name": "Magique Client",
        "packageId": "com.magiquegroup.client",
        "roles": ["External Client", "Corporate Event Partner"],
        "minAndroidSdk": 21,
    },
}


def read_pubspec_version(pubspec_path: Path) -> str:
    if not pubspec_path.is_file():
        return "2.0.0"
    for line in pubspec_path.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if stripped.startswith("version:"):
            return stripped.split(":", 1)[1].strip().split("+")[0] or "2.0.0"
    return "2.0.0"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def run_aws(args: list[str], endpoint_url: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    cmd = ["aws", "s3", *args, "--endpoint-url", endpoint_url]
    return subprocess.run(cmd, check=check, text=True, capture_output=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--channel", required=True, choices=["staging", "prod"])
    parser.add_argument("--environment", required=True)
    parser.add_argument("--bucket", required=True)
    parser.add_argument("--endpoint", required=True)
    parser.add_argument("--build-number", default="")
    parser.add_argument(
        "--app",
        action="append",
        required=True,
        help="Mapping <app-id>=<path-to-apk>:<path-to-pubspec>",
    )
    args = parser.parse_args()

    if not os.environ.get("AWS_ACCESS_KEY_ID") or not os.environ.get("AWS_SECRET_ACCESS_KEY"):
        print("Error: AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY env vars are required.", file=sys.stderr)
        return 1

    manifest_key = f"s3://{args.bucket}/releases/{args.channel}/manifest.json"
    existing_apps: dict[str, dict] = {}

    with tempfile.TemporaryDirectory() as tmpdir:
        tmp_manifest = Path(tmpdir) / "manifest.json"
        pull = run_aws(["cp", manifest_key, str(tmp_manifest)], args.endpoint, check=False)
        if pull.returncode == 0 and tmp_manifest.is_file():
            try:
                loaded = json.loads(tmp_manifest.read_text(encoding="utf-8"))
                for entry in loaded.get("apps", []):
                    aid = entry.get("appId")
                    if aid:
                        existing_apps[aid] = entry
            except json.JSONDecodeError:
                pass

        now_iso = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

        for spec in args.app:
            app_id, rest = spec.split("=", 1)
            apk_str, pubspec_str = rest.split(":", 1)
            apk_path = Path(apk_str)
            pubspec_path = Path(pubspec_str)

            if not apk_path.is_file():
                print(f"Error: APK not found at {apk_path}", file=sys.stderr)
                return 1

            meta = APP_META[app_id]
            base_version = read_pubspec_version(pubspec_path)
            version = f"{base_version}+{args.build_number}" if args.build_number else base_version
            size_bytes = apk_path.stat().st_size
            checksum = sha256_file(apk_path)

            dest_key = f"s3://{args.bucket}/releases/{args.channel}/{app_id}.apk"
            print(f"Uploading {app_id} ({size_bytes} bytes, v{version}) -> {dest_key}")
            run_aws(
                [
                    "cp",
                    str(apk_path),
                    dest_key,
                    "--content-type",
                    "application/vnd.android.package-archive",
                    "--cache-control",
                    "no-store, max-age=0",
                ],
                args.endpoint,
            )

            existing_apps[app_id] = {
                "appId": app_id,
                "name": meta["name"],
                "packageId": meta["packageId"],
                "version": version,
                "sizeBytes": size_bytes,
                "sha256": checksum,
                "updatedAtUtc": now_iso,
                "roles": meta["roles"],
                "minAndroidSdk": meta["minAndroidSdk"],
            }

        ordered_apps = [existing_apps[aid] for aid in APP_META if aid in existing_apps]
        manifest_doc = {
            "environment": args.environment,
            "channel": args.channel,
            "updatedAtUtc": now_iso,
            "apps": ordered_apps,
        }
        tmp_manifest.write_text(json.dumps(manifest_doc, indent=2), encoding="utf-8")
        run_aws(
            [
                "cp",
                str(tmp_manifest),
                manifest_key,
                "--content-type",
                "application/json",
                "--cache-control",
                "no-store, max-age=0",
            ],
            args.endpoint,
        )
        print(f"Updated manifest -> {manifest_key}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
