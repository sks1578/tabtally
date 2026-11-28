#!/bin/sh
# Deploy TabTally to the Onyx testnet (onyx-1).
# Needs: gnokey, a funded key (default name: deployer) in $GNOKEY_HOME, and its password in $GNOKEY_PW_FILE.
# Testnet only. Never commit keys.
set -eu
NS="${NS:?set NS to your g1... address (the address-based namespace)}"
KEY="${KEY:-deployer}"
HOME_DIR="${GNOKEY_HOME:?set GNOKEY_HOME}"
PW_FILE="${GNOKEY_PW_FILE:?set GNOKEY_PW_FILE}"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
CHAIN="${CHAIN:-onyx-1}"
cd "$(dirname "$0")/.."
for pkg in p r; do
  cat "$PW_FILE" | gnokey maketx addpkg -home "$HOME_DIR" -insecure-password-stdin \
    -pkgpath "gno.land/$pkg/$NS/tabtally" -pkgdir "$pkg/tabtally" \
    -gas-fee 30000ugnot -gas-wanted 30000000 -max-deposit 10000000ugnot \
    -chainid "$CHAIN" -remote "$REMOTE" "$KEY"
done
