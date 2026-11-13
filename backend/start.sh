#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/.."

if [ ! -d "backend/.venv" ]; then
    echo "Creating virtual environment..."
    python3 -m venv backend/.venv
    backend/.venv/bin/pip install --upgrade pip
    backend/.venv/bin/pip install -r backend/requirements.txt
fi

export PYTHONPATH=.
echo "Starting Universal Downloader Backend on http://0.0.0.0:8000..."
exec backend/.venv/bin/uvicorn backend.app.main:app --host 0.0.0.0 --port 8000 --reload
