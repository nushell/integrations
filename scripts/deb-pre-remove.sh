#!/bin/sh
# Author: hustcer
# Description: Debian/Ubuntu prerm hook for Nushell.

set -e

# Only act when the package is really being removed, not on upgrade,
# failed-upgrade, or deconfigure.
case "${1:-}" in
	remove) ;;
	*) exit 0 ;;
esac

# On Debian/Ubuntu the shells.d fragment shipped by the package is the source of
# truth: dpkg triggers update-shells when it is removed, so /etc/shells must not
# be touched here.
if [ -x /usr/sbin/update-shells ] && [ -f /usr/share/debianutils/shells.d/nushell ]; then
	exit 0
fi

exec /usr/libexec/nushell/run-nu-hook.sh /usr/libexec/nushell/pre-remove.nu
