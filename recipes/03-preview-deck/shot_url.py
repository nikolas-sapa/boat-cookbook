#!/usr/bin/env python3
"""shot_url.py -- screenshot one URL from inside the sandbox.

Usage: python3 shot_url.py <url>
Writes preview-deck.png next to this script.
"""
import sys
import time

from playwright.sync_api import sync_playwright

url = sys.argv[1]
with sync_playwright() as p:
    b = p.chromium.launch()
    page = b.new_page(viewport={"width": 1280, "height": 800})
    page.goto(url, wait_until="domcontentloaded", timeout=45000)
    time.sleep(0.5)
    page.screenshot(path="/home/user/preview-deck.png")
    b.close()
print("screenshot written")
