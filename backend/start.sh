#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/.."

if [ ! -d "backend/.venv" ]; then
    echo "Creating virtual environment with uv..."
    uv venv --python 3.14 backend/.venv || uv venv backend/.venv
    uv pip install --python backend/.venv/bin/python -r backend/requirements.txt
fi

export PYTHONPATH=.
LAN_IP="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || echo '127.0.0.1')"
echo "Starting Universal Downloader Backend..."
echo "  Local URL:  http://127.0.0.1:8000/health"
echo "  LAN URL:    http://${LAN_IP}:8000/health (use this on physical Android devices on same Wi-Fi)"
exec backend/.venv/bin/uvicorn backend.app.main:app --host 0.0.0.0 --port 8000 --reload
