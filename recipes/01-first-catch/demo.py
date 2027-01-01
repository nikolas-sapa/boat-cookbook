#!/usr/bin/env python3
# Recipe 01 — First Catch. Live demo of boat-lite: boot a sandbox, run
# commands, expose a port, measure boot time and cost, then clean up.
# MIT License. Requires the `boat` CLI on PATH and a signed-in account.
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))  # repo root

from boat_lite import Sandbox  # noqa: E402

NAME = "a-first-catch"  # builder-A prefix; rename to taste


def main() -> None:
    print(f"1. Casting off: creating (or reusing) sandbox {NAME!r} ...")
    started = time.monotonic()
    with Sandbox(NAME) as box:
        print(f"   ready: id={box.id}  booted in {box.boot_seconds:.2f} s "
              f"(measured {time.monotonic() - started:.2f} s total)")

        print("2. Running commands in the sandbox:")
        for cmd in ("uname -sm", "python3 --version", "echo $HOME"):
            out, code = box.exec(cmd)
            print(f"   $ {cmd}\n     -> exit {code}: {out.strip()}")

        out, code = box.exec("exit 7")
        print(f"   exit codes travel too: `exit 7` -> exit {code}")

        print("3. Hosting port 8080 on an HTTPS URL:")
        url = box.host(8080)
        print(f"   {url.split('?')[0]}  (token in the query string, not shown)")

        cost = box.usage()
        print(f"4. Cost so far (measured via `boat usage`): "
              f"${cost['dollars']:.5f} for {cost['seconds']} s on a "
              f"{cost['sandboxType']} machine (x{cost['billingMultiplier']} rate)")
    print("5. Left the `with` block: sandbox deleted and the meter stopped.")

    print("6. One-shot: `boat run` boots, runs, deletes in a single call:")
    out, code = Sandbox.run_one_shot("echo one-shot on $(hostname)")
    print(f"   -> exit {code}: {out.strip()}")


if __name__ == "__main__":
    main()
