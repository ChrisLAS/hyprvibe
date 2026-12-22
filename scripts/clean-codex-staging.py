"""Prune only stale Codex marketplace staging copies on Linux."""
import argparse
import os
from pathlib import Path
import re
import shutil
import stat
import time

STAGING = re.compile(r"openai-bundled\.staging-[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}")
RETENTION = 14 * 86400


def busy(root):
    """Take a best-effort snapshot of open files and working directories."""
    prefix = str(root) + "/"
    for proc in Path("/proc").glob("[0-9]*"):
        try:
            if proc.stat().st_uid != os.getuid():
                continue
            for link in [proc / "cwd", proc / "exe", *(proc / "fd").iterdir()]:
                try:
                    path = os.readlink(link)
                except OSError:
                    continue
                if path.startswith(prefix):
                    yield path[len(prefix):].split("/", 1)[0]
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            continue


def eligible(path, cutoff, device, readonly):
    info = path.lstat()
    if (info.st_uid != os.getuid() or info.st_dev != device
            or max(info.st_mtime, info.st_ctime) >= cutoff):
        return False
    if stat.S_ISREG(info.st_mode):
        return info.st_nlink == 1
    if not stat.S_ISDIR(info.st_mode):
        return False
    if not info.st_mode & stat.S_IWUSR:
        readonly.append(path)
    return all(eligible(child, cutoff, device, readonly) for child in path.iterdir())


def cleanup(home, apply=False, now=None):
    root = home / ".codex/.tmp/bundled-marketplaces"
    if not root.is_dir() or root.resolve() != root:
        return 0
    device = root.stat().st_dev
    cutoff = (time.time() if now is None else now) - RETENTION
    protected = set(busy(root))
    # Include bind mounts on the same filesystem.
    for line in Path("/proc/self/mountinfo").read_text().splitlines():
        mount = line.split()[4].replace(r"\040", " ")
        if mount.startswith(str(root) + "/"):
            protected.add(mount[len(str(root)) + 1:].split("/", 1)[0])
    count = 0
    for path in root.iterdir():
        if not STAGING.fullmatch(path.name) or path.name in protected:
            continue
        try:
            readonly = []
            plugins = path / "plugins"
            if (not eligible(path, cutoff, device, readonly)
                    or not path.is_dir() or list(path.iterdir()) != [plugins]
                    or not plugins.is_dir()):
                continue
            if apply:
                for directory in readonly:
                    directory.chmod(directory.stat().st_mode | stat.S_IWUSR, follow_symlinks=False)
                shutil.rmtree(path)
            count += 1
        except FileNotFoundError:
            continue  # Codex already moved or discarded it.
    return count


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="remove eligible copies")
    apply = parser.parse_args().apply
    print("Removed" if apply else "Would remove", cleanup(Path.home(), apply), "staging copies")
