#!/bin/sh
# Author: hustcer
# Description: RPM %preun hook for Nushell.

set -e

# RPM passes 0 on final removal and 1 (or more) on upgrade/reinstall.
case "${1:-}" in
	0) ;;
	*) exit 0 ;;
esac

exec /usr/libexec/nushell/run-nu-hook.sh /usr/libexec/nushell/pre-remove.nu
