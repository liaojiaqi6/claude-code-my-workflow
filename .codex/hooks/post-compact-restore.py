#!/usr/bin/env python3
"""Restore the explicitly bound research log on compaction or resume."""

import sys

# A read-only turn must not leave an __pycache__ directory in the workspace.
sys.dont_write_bytecode = True

from research_log import run

if __name__ == "__main__":
    run("SessionStart")
