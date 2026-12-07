#!/bin/sh
# Author: hustcer
# Created: 2025/02/25 18:55:20
# Description: Default post-install hook (rpm, apk, archlinux).
# Note: Do not use `set -e`, `exit`, or `exec` here because nFPM embeds this
# script inside Arch Linux's `.INSTALL` `post_install()` function.

/usr/libexec/nushell/run-nu-hook.sh /usr/libexec/nushell/post-install.nu
