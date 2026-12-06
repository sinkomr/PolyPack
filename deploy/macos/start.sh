#!/bin/zsh
# Runs the PolyPack server in production. Started by launchd (see install.sh); also fine to run by hand.
set -eu
REPO="${0:A:h:h:h}"
ENV_FILE="${POLYPACK_ENV:-$HOME/.polypack/env}"
if [[ -f "$ENV_FILE" ]]; then
  set -a
  source "$ENV_FILE"
  set +a
fi
# the server finds the website and the records below its working directory, laid out as in the repository
cd "$REPO"
exec "$REPO/native/target/release/polypack-server"
