#!/usr/bin/env bash
# bandit.sh - connect to a given level of the OverTheWire Bandit wargame.
# Usage: ./scripts/bandit.sh <level>
# The password is typed at the ssh prompt; it is never stored in this file.

if [ "$#" -ne 1 ]; then
    echo "usage: $0 <level>" >&2
    exit 1
fi

if ! [[ "$1" =~ ^[0-9]+$ ]]; then
    echo "error: level must be a number, got '$1'" >&2
    exit 1
fi

# 10# forces base 10, so "05" becomes 5 and not an invalid octal number
level=$((10#$1))

exec ssh "bandit${level}@bandit.labs.overthewire.org" -p 2220
