#!/bin/sh
# Author: hustcer
# Created: 2025/02/25 18:55:20
# cspell:words ostree roothome

set -e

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

# On Debian/Ubuntu /etc/shells is managed by debianutils from the fragment in
# /usr/share/debianutils/shells.d (applied by a dpkg trigger after this hook),
# so don't edit it directly. Older releases without update-shells fall back to
# the nu script's own handling.
if [ -x /usr/sbin/update-shells ] && [ -f /usr/share/debianutils/shells.d/nushell ]; then
	nu /usr/libexec/nushell/post-install.nu --skip-shells
else
	nu /usr/libexec/nushell/post-install.nu
fi
