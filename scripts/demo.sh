#!/bin/sh
# Live demo on Onyx: three friends open a tab, log two expenses and settle up.
# Env: NS (realm namespace), GNOKEY_HOME, GNOKEY_PW_FILE, ALICE/BOB/CAROL (key names), ALICE_ADDR BOB_ADDR CAROL_ADDR
set -eu
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
CHAIN="${CHAIN:-onyx-1}"
PKG="gno.land/r/${NS:?}/tabtally"
call() { # key func send args...
  key="$1"; fn="$2"; send="$3"; shift 3
  n=$#; i=0
  while [ "$i" -lt "$n" ]; do a="$1"; shift; set -- "$@" -args "$a"; i=$((i+1)); done
  if [ -n "$send" ]; then set -- "$@" -send "$send"; fi
  cat "$GNOKEY_PW_FILE" | gnokey maketx call -home "$GNOKEY_HOME" -insecure-password-stdin \
    -pkgpath "$PKG" -func "$fn" -gas-fee 20000ugnot -gas-wanted 20000000 \
    -chainid "$CHAIN" -remote "$REMOTE" "$@" "$key" 2>&1 | grep -E "OK!|TX HASH|VM panic|rror:" || true
}
ID="${TAB_ID:-1}"
call "${ALICE:-deployer}" CreateTab "" "Lisbon trip" "$BOB_ADDR,$CAROL_ADDR"
call "${ALICE:-deployer}" AddExpense "" "$ID" "Hotel (2 nights)" 9000000 "" ""
call "${BOB:-bob}" AddExpense "" "$ID" "Taxi" 3000000 "$BOB_ADDR,$CAROL_ADDR" ""
call "${CAROL:-carol}" Settle 4500000ugnot "$ID" "$ALICE_ADDR"
call "${BOB:-bob}" Settle 1500000ugnot "$ID" "$ALICE_ADDR"
gnokey query vm/qrender -data "$PKG:tab/$ID" -remote "$REMOTE"
