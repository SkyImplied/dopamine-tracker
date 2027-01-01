#!/usr/bin/env python3

import argparse
import os
import plistlib
import re
import tempfile
from pathlib import Path

REQUIRED_KEYS = (
    "BUNDLE_ID",
    "API_KEY",
    "GOOGLE_APP_ID",
    "PROJECT_ID",
    "GCM_SENDER_ID",
    "CLIENT_ID",
    "REVERSED_CLIENT_ID",
)


def main():
    parser = argparse.ArgumentParser(description="Configure FlyMe with the Firebase iOS plist.")
    parser.add_argument("plist", type=Path, help="GoogleService-Info.plist downloaded from Firebase")
    args = parser.parse_args()

    try:
        with args.plist.open("rb") as source:
            values = plistlib.load(source)
    except (OSError, ValueError, plistlib.InvalidFileException) as error:
        parser.error(f"Cannot read Firebase plist: {error}")

    if not isinstance(values, dict):
        parser.error("Firebase plist must contain a dictionary.")

    for key in REQUIRED_KEYS:
        value = values.get(key)
        if not isinstance(value, str) or not re.fullmatch(r"[A-Za-z0-9_.:-]+", value):
            parser.error(f"Missing or invalid {key}. Enable Google sign-in and download the iOS plist again.")

    client_id = values["CLIENT_ID"]
    if not client_id.endswith(".apps.googleusercontent.com"):
        parser.error("CLIENT_ID must be a Google OAuth client ID.")
    if values["REVERSED_CLIENT_ID"] != ".".join(reversed(client_id.split("."))):
        parser.error("REVERSED_CLIENT_ID does not match CLIENT_ID.")

    destination = Path(__file__).resolve().parents[1] / "FlyMe" / "CloudAccount.local.xcconfig"
    preserved_lines = []
    if destination.exists():
        for line in destination.read_text(encoding="utf-8").splitlines():
            if line.strip().startswith("FLYME_LOGIN_ACCESS_KEY_HASH"):
                preserved_lines.append(line)

    with tempfile.NamedTemporaryFile("w", dir=destination.parent, delete=False) as config:
        temporary_path = Path(config.name)
        for key in REQUIRED_KEYS:
            config.write(f"FLYME_FIREBASE_{key} = {values[key]}\n")
        for line in preserved_lines:
            config.write(f"{line}\n")
    try:
        os.replace(temporary_path, destination)
    finally:
        temporary_path.unlink(missing_ok=True)

    print(f"Wrote {destination}")
    print(f"Configured iOS bundle ID: {values['BUNDLE_ID']}")


if __name__ == "__main__":
    main()
