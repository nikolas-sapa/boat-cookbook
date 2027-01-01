#!/usr/bin/env python3
"""The Lighthouse: writes one timestamped beacon line to light.log every 10 seconds.

Deliberately boring. It exists only to prove that the process it runs in
came back by itself after a stop/resume: the log's timestamps tell the story.
"""
import time
from datetime import datetime, timezone

LOG = "/home/user/lighthouse/light.log"

while True:
    with open(LOG, "a") as f:
        f.write(
            datetime.now(timezone.utc).isoformat(timespec="seconds")
            + " beacon ok\n"
        )
    time.sleep(10)
