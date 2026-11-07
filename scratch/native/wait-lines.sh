#!/bin/bash
# Waits until file $1 has at least $2 lines containing "backend", or an error line.
until [ "$(grep -c backend "$1")" -ge "$2" ] || grep -q -i error "$1"; do sleep 5; done
echo finished
