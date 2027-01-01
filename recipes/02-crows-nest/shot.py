#!/usr/bin/env python3
"""shot.py -- take screenshots from inside a boat.dev sandbox.

Runs on the sandbox. Requires: python3 + playwright (installed by shoot.sh).
Writes PNGs to ~/shots/ and prints one line per shot.
"""
import json
import pathlib
import time

from playwright.sync_api import sync_playwright

SITES = [
    ("example", "https://example.com"),
    ("wikipedia", "https://en.wikipedia.org/wiki/Main_Page"),
    ("gnu", "https://www.gnu.org"),
]

OUT = pathlib.Path.home() / "shots"
OUT.mkdir(exist_ok=True)

started = time.monotonic()
results = []
with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page(viewport={"width": 1280, "height": 800})
    for name, url in SITES:
        t0 = time.monotonic()
        page.goto(url, wait_until="domcontentloaded", timeout=45000)
        path = OUT / f"{name}.png"
        page.screenshot(path=str(path))
        size = path.stat().st_size
        results.append({"name": name, "url": url, "file": str(path),
                        "bytes": size, "load_s": round(time.monotonic() - t0, 2)})
    browser.close()

elapsed = round(time.monotonic() - started, 2)
print(json.dumps({"shots": results, "elapsed_s": elapsed}, indent=2))
