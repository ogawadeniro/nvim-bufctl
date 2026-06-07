#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

nvim --headless --cmd "set rtp+=." -l "$ROOT/tests/run.lua"
