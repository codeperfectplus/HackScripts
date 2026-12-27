#!/usr/bin/env python3

# Script to show the latest version and release date of PyPI packages
# status: tested
# published by: Deepak Raj
# published on: 2025-06-01

"""Usage: python3 pypi_package_info.py [package ...]   (asks for a name if none is given)"""

import json
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime

TIMEOUT_SECONDS = 10


def get_pypi_package_info(package_name):
    """Return name, latest version and release date, or {"error": message}."""
    url = f"https://pypi.org/pypi/{urllib.parse.quote(package_name, safe='')}/json"

    try:
        with urllib.request.urlopen(url, timeout=TIMEOUT_SECONDS) as response:
            data = json.load(response)
    except urllib.error.HTTPError as err:
        if err.code == 404:
            return {"error": f"Package '{package_name}' was not found on PyPI"}
        return {"error": f"HTTP error occurred: {err}"}
    except (OSError, ValueError) as err:
        return {"error": f"Could not reach PyPI: {err}"}

    # "urls" lists the files of the latest version
    last_updated = "N/A"
    if data["urls"]:
        upload_time = data["urls"][0]["upload_time_iso_8601"]
        last_updated = datetime.fromisoformat(upload_time.replace("Z", "+00:00")).strftime("%Y-%m-%d %H:%M:%S")

    return {
        "name": data["info"]["name"],
        "latest_version": data["info"]["version"],
        "last_updated": last_updated,
    }


def main():
    packages = sys.argv[1:] or [input("Enter PyPI package name: ").strip()]
    failed = False
    for package in packages:
        if not package:
            sys.exit("The package name cannot be empty.")
        info = get_pypi_package_info(package)
        if "error" in info:
            print(info["error"], file=sys.stderr)
            failed = True
        else:
            print(f"{info['name']} {info['latest_version']} (released {info['last_updated']} UTC)")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
