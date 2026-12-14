#!/bin/zsh
# Wrapper for hbbs (launchd: com.lucas.rustdesk-hbbs). hbbs drops a -r relay name that it
# cannot resolve at start, and logs relay-servers=[]. After an M4 restart DNS (AdGuard, also
# on this Mac) can come up later than hbbs. So wait until the relay name resolves (max 5 min),
# then start the real binary with the same arguments. See docs/DUO.md in rustdesk-duo.
relay_host=rustdesk-ws.lucasagenda.dpdns.org
for i in {1..150}; do
  /usr/bin/dscacheutil -q host -a name $relay_host 2>/dev/null | grep -q '^ip' && break
  (( i == 1 )) && print -u2 "$(date '+%F %T') hbbs-wrapper: waiting for DNS of $relay_host"
  sleep 2
done
# Run as a child (not exec): an exec from this script into hbbs.real made launchd's first spawn
# end with OS_REASON_CODESIGNING. Forward launchd's stop signal to the child.
/Users/lucas/rustdesk-server/hbbs.real "$@" &
child=$!
trap 'kill -TERM $child 2>/dev/null' TERM INT HUP
wait $child; rc=$?
# A stop signal ends the first wait early: wait again until the child has exited.
kill -0 $child 2>/dev/null && { wait $child; rc=$?; }
exit $rc
