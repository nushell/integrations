#!/bin/sh
# Author: hustcer
# Created: 2025/03/10 08:35:20
# Description: Default pre-remove hook (apk, archlinux).
# Both apk (.pre-deinstall) and pacman (pre_remove) only run this hook on real
# removal and pass the package version as $1.
# Note: Do not use `set -e`, `exit`, or `exec` here because nFPM embeds this
# script inside Arch Linux's `.INSTALL` `pre_remove()` function.

/usr/libexec/nushell/run-nu-hook.sh /usr/libexec/nushell/pre-remove.nu
