#!/bin/sh
# The kernel doesn't mount /dev for a root file system in its own image, so
# without this init would run without a console

mount -t devtmpfs devtmpfs /dev
exec /sbin/init "$@" < /dev/console > /dev/console 2>&1
