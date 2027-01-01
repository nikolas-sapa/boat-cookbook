#!/usr/bin/env python3
"""The Drifter: the control experiment. Started by hand with nohup, NOT a
systemd service. Same heartbeat as the lighthouse, different fate expected:
the docs say a hand-started process does not come back after a stop/resume.
"""
import time
from datetime import datetime, timezone

LOG = "/home/user/lighthouse/drifter.log"

while True:
    with open(LOG, "a") as f:
        f.write(
            datetime.now(timezone.utc).isoformat(timespec="seconds")
            + " drifter adrift\n"
        )
    time.sleep(10)
