#!/usr/bin/env python3
"""Nonblocking reminder for the explicitly opted-in research task."""

import sys

# A read-only turn must not leave an __pycache__ directory in the workspace.
sys.dont_write_bytecode = True

from research_log import run

if __name__ == "__main__":
    run("Stop")
