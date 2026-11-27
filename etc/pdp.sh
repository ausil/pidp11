#!/bin/bash
# Attach to the PiDP-11 console (the screen session named "pidp11").
#
# On a Raspberry Pi the session belongs to the logged-in user, so we use
# screen directly and take over the session (-d -r).
#
# When the packaged system service is installed there is a "pidp11" user
# that owns the session, in its own socket directory (/run/pidp11/screen,
# see packaging/pidp11-screen). Other users reach it through sudo and the
# pidp11-attach wrapper, which knows that directory (see
# packaging/pidp11.sudoers), and share it with -x so several people can
# attach at once.

svc_user=pidp11
svc_attach=/usr/libexec/pidp11/pidp11-attach
if getent passwd "$svc_user" >/dev/null && [ "$(id -un)" != "$svc_user" ]; then
	scr="sudo -n -u $svc_user $svc_attach"
	list="-ls"
	attach=""
else
	# The service account itself (or a Pi without the service): plain
	# screen, in the service's socket directory when there is one.
	[ -d /run/pidp11/screen ] && [ "$(id -un)" = "$svc_user" ] &&
		export SCREENDIR=/run/pidp11/screen
	scr="screen"
	list="-ls pidp11"
	attach="-d -r"
fi

procs=$($scr $list | grep -Ec '[0-9]+\.pidp11')
if [ "$procs" -ne 0 ]; then
	exec $scr $attach
fi
echo "PiDP-11 is not running." >&2
exit 1
