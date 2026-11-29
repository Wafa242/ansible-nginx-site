#!/bin/sh
set -eu

if [ ! -s /run/ssh-source/id_ed25519 ]; then
    echo "Missing SSH private key at /run/ssh-source/id_ed25519" >&2
    exit 1
fi

install -d -m 0700 /run/ssh
install -m 0600 /run/ssh-source/id_ed25519 /run/ssh/id_ed25519
exec "$@"
