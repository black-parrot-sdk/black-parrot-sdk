#!/bin/sh

[ "$1" = start ] || exit 0
uname -a
echo "[bsg] About to poweroff"
poweroff -f
