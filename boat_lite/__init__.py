# boat-lite — a small, idiomatic Python facade over the `boat` CLI.
# Copyright (c) 2027 Nikolas Sapalidis. MIT License.
"""boat-lite: drive boat.dev sandboxes from Python in a few lines.

The `boat` CLI (https://boat.dev) creates ephemeral Linux sandboxes, billed
by the second. This module wraps that CLI in a `Sandbox` object: boot, drive,
measure and clean up without shelling out by hand. Each call maps to one
`boat` command via `subprocess` — no extra auth, standard library only.

    from boat_lite import Sandbox
    with Sandbox("my-demo") as box:          # creates, or reuses a live one
        out, code = box.exec("uname -sm")    # (stdout, exit_code)
        print(box.usage())                   # cost dict from `boat usage`
    # leaving the `with` block deletes the sandbox
    Sandbox.run_one_shot("echo hi")          # `boat run`: boot, run, delete

Requires the `boat` CLI on PATH and a signed-in account (`boat status`).
"""
from __future__ import annotations

import json
import shutil
import subprocess
import time
from typing import Sequence, Union

__all__ = ["Sandbox", "BoatError"]
__version__ = "0.1.0"

Cmd = Union[str, Sequence[str]]
# Alive-enough-to-reuse states (`boat new` events say starting/ready, `boat list`
# says provisioning/running/idle — accept both vocabularies).
_LIVE_STATES = {"provisioning", "starting", "ready", "running", "idle"}


class BoatError(RuntimeError):
    """Raised when a `boat` command fails or returns unusable output."""


def _boat(args: Sequence[str], *, check: bool = True, timeout: float = 300.0) -> str:
    """Run `boat <args>`, return stdout; raise BoatError when check fails."""
    exe = shutil.which("boat")
    if exe is None:
        raise BoatError("the `boat` CLI is not on PATH; install it from https://boat.dev")
    try:
        proc = subprocess.run([exe, *args], capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired as exc:
        raise BoatError(f"boat {args[0]} timed out after {timeout}s") from exc
    if check and proc.returncode != 0:
        detail = proc.stderr.strip() or proc.stdout.strip()
        raise BoatError(f"boat {args[0]} failed (exit {proc.returncode}): {detail}")
    return proc.stdout


def _objects(text: str) -> list[dict]:
    """Extract the JSON objects a boat command printed (whole-doc or JSONL)."""
    try:
        doc = json.loads(text)
        return [doc] if isinstance(doc, dict) else list(doc)
    except json.JSONDecodeError:
        pass
    found: list[dict] = []
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("{"):
            try:
                found.append(json.loads(line))
            except json.JSONDecodeError:
                pass  # CLI chatter; skip it
    return found


class Sandbox:
    """One boat.dev sandbox: created-or-reused on construction, deleted on exit.
    A live sandbox with the same name (per `boat list`) is adopted instead of
    booted again; otherwise one is created with `boat new --name <name>
    --ttl <ttl>` and awaited until ready. `boot_seconds` records the duration."""

    def __init__(self, name: str, *, ttl: int = 1800) -> None:
        self.name, self.id, self.boot_seconds = name, None, None
        started = time.monotonic()
        listed = _objects(_boat(["list", "--json", "--all"]))
        live = [box for box in (listed[0].get("sandboxes", []) if listed else [])
                if box.get("name") == name and box.get("state") in _LIVE_STATES]
        if live:
            self.id = live[0]["id"]
        else:
            for obj in _objects(_boat(["new", "--name", name, "--ttl", str(ttl), "--json"])):
                if obj.get("event") in ("created", "ready") and obj.get("id"):
                    self.id = obj["id"]
                    break
        if self.id is None:
            raise BoatError(f"could not create or find sandbox named {name!r}")
        self.boot_seconds = time.monotonic() - started

    def delete(self) -> None:
        """Delete the sandbox (idempotent; errors are swallowed)."""
        if self.id is not None:
            try:
                _boat(["delete", "--yes", self.id, "--json"])
            except BoatError:
                pass
        self.id = None

    def __enter__(self) -> "Sandbox":
        return self

    def __exit__(self, *_exc: object) -> None:
        self.delete()

    def exec(self, cmd: Cmd) -> tuple[str, int]:
        """Run a command in the sandbox; return (stdout, exit_code). A str is
        run through `sh -c`; a sequence is passed to the CLI verbatim."""
        argv = ["exec", self._live_id(), "--json"]
        argv += ["sh", "-c", cmd] if isinstance(cmd, str) else list(cmd)
        exit_code, stdout = None, ""
        for obj in _objects(_boat(argv, check=False)):
            if "exitCode" in obj:
                exit_code, stdout = int(obj["exitCode"]), obj.get("stdout", "")
        if exit_code is None:
            raise BoatError(f"exec got no exit frame; last object: {stdout!r}")
        return stdout, exit_code

    def host(self, port: int) -> str:
        """Expose a sandbox port on a token-gated HTTPS URL and return it."""
        for obj in _objects(_boat(["host", self._live_id(), str(port), "--json"])):
            if "url" in obj:
                return obj["url"]
        raise BoatError("host returned no URL")

    def usage(self) -> dict:
        """Return this sandbox's cost dict (`boat usage`): dollars, seconds, ..."""
        for obj in _objects(_boat(["usage", self._live_id(), "--json"])):
            if "dollars" in obj:
                return obj
        raise BoatError("usage returned no cost data")

    @staticmethod
    def run_one_shot(cmd: Cmd, *, name: str = "boat-lite-oneshot") -> tuple[str, int]:
        """Run one command in a fresh sandbox via `boat run`, then delete it."""
        argv = ["run", "--json", "--name", name]
        argv += ["sh", "-c", cmd] if isinstance(cmd, str) else list(cmd)
        exit_code, chunks = None, []
        for obj in _objects(_boat(argv, check=False)):
            if obj.get("type") == "stdout":
                chunks.append(obj.get("data", ""))
            elif "exitCode" in obj:
                exit_code = int(obj["exitCode"])
        if exit_code is None:
            raise BoatError("run_one_shot got no exit frame")
        return "".join(chunks), exit_code

    def _live_id(self) -> str:
        if self.id is None:
            raise BoatError("sandbox is deleted; make a new Sandbox to continue")
        return self.id
