#!/usr/bin/env python3
"""
Deploy a release AAB to Google Play Store.

Usage:
  uv run python3 scripts/deploy_android.py                  # upload to internal track
  uv run python3 scripts/deploy_android.py --track alpha
  uv run python3 scripts/deploy_android.py --track production
"""

import argparse
import subprocess
import sys
from pathlib import Path

from google.oauth2 import service_account
from googleapiclient.discovery import build
from googleapiclient.http import MediaFileUpload

PACKAGE_NAME = "com.arcod.zeeyou"
CREDENTIALS_FILE = "android/play-store-credentials.json"
AAB_PATH = "build/app/outputs/bundle/release/app-release.aab"
SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]


def get_service():
    credentials = service_account.Credentials.from_service_account_file(
        CREDENTIALS_FILE, scopes=SCOPES
    )
    return build("androidpublisher", "v3", credentials=credentials)


def build_aab():
    print("Building release AAB...")
    result = subprocess.run(
        ["flutter", "build", "appbundle", "--release", "--no-tree-shake-icons"],
        check=True,
    )
    print("Build complete.")


def upload(track: str, release_notes: str | None = None):
    aab = Path(AAB_PATH)
    if not aab.exists():
        print(f"AAB not found at {AAB_PATH} — building first...")
        build_aab()

    service = get_service()

    print(f"Creating edit for {PACKAGE_NAME}...")
    edit = service.edits().insert(packageName=PACKAGE_NAME, body={}).execute()
    edit_id = edit["id"]

    print(f"Uploading {aab} ({aab.stat().st_size // 1_000_000} MB)...")
    bundle = (
        service.edits()
        .bundles()
        .upload(
            packageName=PACKAGE_NAME,
            editId=edit_id,
            media_body=MediaFileUpload(str(aab), mimetype="application/octet-stream"),
        )
        .execute()
    )
    version_code = bundle["versionCode"]
    print(f"Uploaded versionCode: {version_code}")

    release = {"status": "completed", "versionCodes": [str(version_code)]}
    if release_notes:
        release["releaseNotes"] = [{"language": "en-US", "text": release_notes}]

    service.edits().tracks().update(
        packageName=PACKAGE_NAME,
        editId=edit_id,
        track=track,
        body={"releases": [release]},
    ).execute()
    print(f"Assigned to track: {track}")

    service.edits().commit(packageName=PACKAGE_NAME, editId=edit_id).execute()
    print(f"✓ Successfully published versionCode {version_code} to '{track}' track.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Deploy AAB to Google Play Store")
    parser.add_argument(
        "--track",
        default="internal",
        choices=["internal", "alpha", "beta", "production"],
        help="Target track (default: internal)",
    )
    parser.add_argument("--notes", default=None, help="Release notes (en-US)")
    parser.add_argument(
        "--build", action="store_true", help="Build the AAB before uploading"
    )
    args = parser.parse_args()

    if args.build:
        build_aab()

    upload(track=args.track, release_notes=args.notes)
