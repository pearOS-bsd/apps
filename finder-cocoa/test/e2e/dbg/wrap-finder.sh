#!/bin/bash
# wrap-finder.sh ["VAR=1 VAR2=2"]: the Finder that launchd starts runs behind a sh wrapper that sets the given environment (the wrapper and the real binary
# stay: Contents/Resources/real/Finder), then the Finder is restarted (SIGTERM, launchd starts it again) and its pid printed.  No variables: the plain wrapper.
# `wrap-finder.sh --unwrap` puts the original Finder back.  Call under flock.
MV="$1"
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
g() { ssh $K -p 2224 root@localhost "$@" < /dev/null; }
M=/System/Library/CoreServices/Finder.app/Contents
if [ "$MV" = "--unwrap" ]; then
	g "[ -f $M/Resources/real/Finder ] && mv -f $M/Resources/real/Finder $M/MacOS/Finder; kill -TERM \$(pgrep -x Finder | head -1); sleep 40; pgrep -x Finder"
	exit
fi
g "mkdir -p $M/Resources/real; [ -f $M/Resources/real/Finder ] || mv $M/MacOS/Finder $M/Resources/real/Finder
printf '#!/bin/sh\nexec env $MV $M/Resources/real/Finder \"\$@\"\n' > $M/MacOS/Finder; chmod 755 $M/MacOS/Finder; rm -f /tmp/finder-crash.txt
kill -TERM \$(pgrep -x Finder | head -1); sleep ${WAIT:-45}; pgrep -x Finder"
