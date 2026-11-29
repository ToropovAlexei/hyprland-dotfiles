#!/usr/bin/env python3
"""Capture installed Arch packages, their install reasons, and available sources."""

import json
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import urlencode
from urllib.request import urlopen


def pacman_lines(*args):
    return subprocess.check_output(["pacman", *args], text=True).splitlines()


def aur_packages(names):
    found = set()
    for start in range(0, len(names), 100):
        query = urlencode([("arg[]", name) for name in names[start:start + 100]])
        with urlopen(f"https://aur.archlinux.org/rpc/v5/info?{query}", timeout=30) as reply:
            data = json.load(reply)
        if data.get("type") != "multiinfo":
            raise RuntimeError(f"AUR returned an unexpected response: {data.get('type')}")
        found.update(package["Name"] for package in data["results"])
    return found


def main():
    installed = [line.split() for line in pacman_lines("-Q")]
    explicit = set(pacman_lines("-Qqe"))
    repositories = {}
    for line in pacman_lines("-Sl"):
        repo, name, *_ = line.split()
        repositories.setdefault(name, repo)

    aur = aur_packages(sorted(name for name, _ in installed if name not in repositories))
    manifest = Path(__file__).resolve().parent.parent / "packages" / "installed.tsv"
    lines = ["# name\tversion\tsource\treason"]
    for name, version in sorted(installed):
        source = repositories.get(name, "aur" if name in aur else "local")
        reason = "explicit" if name in explicit else "dependency"
        lines.append(f"{name}\t{version}\t{source}\t{reason}")
    with TemporaryDirectory(dir=manifest.parent) as directory:
        snapshot = Path(directory) / manifest.name
        snapshot.write_text("\n".join(lines) + "\n", encoding="utf-8")
        snapshot.replace(manifest)
    print(f"{manifest}: {len(installed)} packages, {len(explicit)} explicit")


if __name__ == "__main__":
    main()
