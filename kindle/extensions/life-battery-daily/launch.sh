#!/bin/sh
BASE=$(CDPATH= cd "$(dirname "$0")" && pwd) || exit 1
# run.sh owns the atomic locks; duplicate starts cannot launch another controller.
(trap '' HUP; exec /bin/sh "$BASE/run.sh" < /dev/null > /dev/null 2>&1) &
