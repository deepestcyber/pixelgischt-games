#!/usr/bin/env bash
# Plays Texils from the keyboard, without a phone: opens the game for player 1
# and sends the keys as input lines to the captain's development port. The
# captain offers the game as "texils".
#
#   a / d    move left / right
#   w / q    turn clockwise / counter-clockwise
#   s        down held on, or off again
#   space    drop
#   x        quit
#
# Usage: texils/play.sh [HOST [PORT]]   (default 127.0.0.1 1341)
set -euo pipefail
host=${1:-127.0.0.1}
port=${2:-1341}

exec 3<>"/dev/tcp/$host/$port"
# The captain answers each line; nobody reads it here.
cat <&3 >/dev/null &
trap 'kill $! 2>/dev/null; stty sane' EXIT
stty -echo -icanon min 1

printf 'open 1 texils\nstart 1\n' >&3

tap() {
	printf '1 %s 1\n1 %s 0\n' "$1" "$1"
}

down=0
echo "a d: move   w q: turn   s: down on/off   space: drop   x: quit"
while IFS= read -rsn1 key; do
	case $key in
	a) tap left ;;
	d) tap right ;;
	w) tap rotate ;;
	q) tap rotate_ccw ;;
	s)
		down=$((1 - down))
		echo "1 down $down"
		;;
	' ' | '') tap drop ;;
	x) break ;;
	*) continue ;;
	esac >&3
done
