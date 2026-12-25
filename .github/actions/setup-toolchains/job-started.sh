#!/usr/bin/env bash
# Scope downloads to a repository and a main push or one PR. Slots still share a user
# and must trust one another. A failed or skipped hook leaves job-local defaults.
python3 -I - <<'PY' || echo "::warning::Could not prepare shared package caches"
import fcntl
import os
import re
import shutil
from pathlib import Path

env = os.environ
repo = env.get("GITHUB_REPOSITORY_ID", "")
tools = env.get("RUNNER_TOOL_CACHE")
if not tools or not re.fullmatch("[0-9]+", repo):
    raise SystemExit
event, ref = env.get("GITHUB_EVENT_NAME"), env.get("GITHUB_REF", "")
pr = re.fullmatch("refs/pull/([0-9]+)/merge", ref)
if event == "push" and ref == "refs/heads/main":
    scope = "main"
elif event == "pull_request" and pr:
    scope = f"pr-{pr[1]}"
else:
    raise SystemExit

base = Path(tools) / "packages"
root = base / repo / scope
home = Path.home()
root.parent.mkdir(parents=True, exist_ok=True)
if scope != "main":
    # Keep the last PR per slot. Retire a directory only after its last user moves on.
    # Rename under the lock so a returning PR can start fresh while the old tree is removed.
    retired = None
    with (base / ".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        root.mkdir(exist_ok=True)
        marker = ".slot-" + home.name
        (root / marker).touch()
        for old in base.glob(f"[0-9]*/pr-*/{marker}"):
            if old.parent == root:
                continue
            old.unlink()
            if not any(old.parent.glob(".slot-*")):
                retired = old.parent.rename(base / f".retired-{os.getpid()}")
    if retired:
        shutil.rmtree(retired, ignore_errors=True)

# Deno also keeps application data and history. Share just npm downloads.
for name in ("uv", "bun", "deno/npm"):
    local = home / "work/_cache" / name
    local.parent.mkdir(parents=True, exist_ok=True)
    (root / name).mkdir(parents=True, exist_ok=True)
    if not local.exists() and not local.is_symlink():
        local.symlink_to(root / name)
PY
