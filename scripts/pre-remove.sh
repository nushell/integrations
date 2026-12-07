#!/bin/sh
# Author: hustcer
# Created: 2025/03/10 08:35:20
# cspell:words ostree roothome

set -e

# Only act when the package is really being removed. Package managers run this
# hook on upgrades too, and removing the shell entry then would be wrong:
#   deb: $1 is remove|purge on removal, upgrade|failed-upgrade|deconfigure otherwise
#   rpm: $1 is 0 on removal, 1 (or more) on upgrade
#   apk/archlinux: no argument is passed and the hook only runs on removal
case "${1:-}" in
	""|remove|purge|0) ;;
	*) exit 0 ;;
esac

# On Debian/Ubuntu the shells.d fragment shipped by the package is the source of
# truth: dpkg triggers update-shells when it is removed, so /etc/shells must not
# be touched here.
if [ -x /usr/sbin/update-shells ] && [ -f /usr/share/debianutils/shells.d/nushell ]; then
	exit 0
fi

# Even with XDG_CONFIG_HOME, nu fails without a HOME variable set and UID
# without a user account.
# See https://github.com/nushell/nushell/issues/18902
if [ -z "${HOME:-}" ]; then
	export HOME="${PWD:-/}"
fi

# Running nu in the rpm-ostree script environment requires a config directory.
if [ -z "${XDG_CONFIG_HOME:-}" ]; then
	export XDG_CONFIG_HOME="$HOME/.config"
fi

# Repair only the standard Atomic root home when using its default config path.
# An explicit config path elsewhere must not require creating HOME.
if [ "$HOME" = /root ] && [ "$XDG_CONFIG_HOME" = /root/.config ] &&
	[ -L /root ] && [ ! -e /root ] && [ ! -L /var ] &&
	[ ! -e /var/roothome ] && [ ! -L /var/roothome ]; then
	case "$(readlink /root)" in
		/var/roothome|var/roothome)
			mkdir -m 0700 /var/roothome
			;;
	esac
fi
mkdir -p "$XDG_CONFIG_HOME"

nu /usr/libexec/nushell/pre-remove.nu
