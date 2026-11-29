#!/bin/sh
set -eu

if [ ! -s /run/authorized_keys ]; then
    echo "Missing SSH public key at /run/authorized_keys" >&2
    exit 1
fi

install -d -m 0700 -o deploy -g deploy /home/deploy/.ssh
install -m 0600 -o deploy -g deploy /run/authorized_keys /home/deploy/.ssh/authorized_keys
ssh-keygen -A
exec /usr/sbin/sshd -D -e
