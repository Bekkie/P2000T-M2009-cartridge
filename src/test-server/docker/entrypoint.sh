#!/bin/sh
set -eu

echo "[ENTRYPOINT] Check for updates in p2000t/software..."
if [ -d "/software/.git" ]; then
    git -C /software pull --ff-only || echo "[ENTRYPOINT] Warning: git pull failed (offline?), start with existing files."
else
    git clone --depth 1 https://github.com/p2000t/software /software
fi

set -- --host 0.0.0.0 --port 8082 --readonly --file /software/disks --file /software/cassettes
if [ -d "/custom" ]; then
    echo "[ENTRYPOINT] Own media folder (/custom) found: will be added to the disk-list."
    set -- "$@" --file /custom
fi

if [ -d "/dumps" ]; then
    echo "[ENTRYPOINT] Dump-folder (/dumps) found: disk dumps enabled."
    set -- "$@" --images /dumps
fi

echo "[ENTRYPOINT] P2000T FTP Server starting..."
exec python /app/myftpserver.py "$@"
