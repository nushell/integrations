#!/bin/sh
# Author: hustcer
# Description: Debian/Ubuntu postinst hook for Nushell.

set -e

# Only run on package configuration, not rollback actions
# (abort-upgrade, abort-remove, abort-deconfigure).
case "${1:-}" in
	configure) ;;
	*) exit 0 ;;
esac

# On Debian/Ubuntu /etc/shells is managed by debianutils from the fragment in
# /usr/share/debianutils/shells.d (applied by a dpkg trigger after this hook),
# so don't edit it directly. Older releases without update-shells fall back to
# the nu script's own handling.
if [ -x /usr/sbin/update-shells ] && [ -f /usr/share/debianutils/shells.d/nushell ]; then
	exec /usr/libexec/nushell/run-nu-hook.sh /usr/libexec/nushell/post-install.nu --skip-shells
else
	exec /usr/libexec/nushell/run-nu-hook.sh /usr/libexec/nushell/post-install.nu
fi
