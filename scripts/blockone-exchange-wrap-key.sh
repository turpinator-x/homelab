#!/usr/bin/env bash
# Owner step, once per environment: make the pair that locks clients' exchange API keys and store both halves
# SOPS-encrypted. Nothing is printed and no plaintext touches the disk. The private half goes into its own Secret,
# which only the worker mounts (apps/base/blockone-crypto-tax-exchange-keys).
#
#   scripts/blockone-exchange-wrap-key.sh staging|production
#
# Needs sops and a python that has the app (NFTCB_PYTHON; default: the app repo's .venv). Staging and production
# each get their own pair. It refuses to replace an existing one: a new private key can't open stored keys.
set -euo pipefail
shopt -s inherit_errexit

die() { echo "blockone-exchange-wrap-key: $*" >&2; exit 1; }
usage() { echo "usage: $0 staging|production" >&2; exit 2; }

[ "$#" -eq 1 ] || usage
case "$1" in
  staging) dir=apps/staging/blockone-crypto-tax-staging ;;
  production) dir=apps/staging/blockone-crypto-tax ;;
  *) usage ;;
esac

cd "$(dirname "${BASH_SOURCE[0]}")/.."
python=${NFTCB_PYTHON:-$HOME/projects/blockone-crypto-tax/.venv/bin/python}
command -v sops > /dev/null || die "sops is not installed"
[ -x "$python" ] || die "no python at $python (set NFTCB_PYTHON)"

public_file=$dir/blockone-exchange-public-secret.yaml
private_file=$dir/blockone-exchange-private-secret.yaml
for f in "$public_file" "$private_file"; do
  [ ! -e "$f" ] || die "$f exists. A new pair would strand every stored key; see the app's exchange-api-keys decision"
done

pair=$("$python" -P -m nftcb.web.exchange_vault keygen)
public=$(sed -n 's/^BLOCKONE_WEB_EXCHANGE_WRAP_PUBLIC=//p' <<< "$pair")
private=$(sed -n 's/^BLOCKONE_WEB_EXCHANGE_UNWRAP_KEY=//p' <<< "$pair")
unset pair
shape='^[A-Za-z0-9_-]{43}=$'
[[ $public =~ $shape ]] || die "keygen gave no usable public key"
[[ $private =~ $shape ]] || die "keygen gave no usable private key"
[ "$public" != "$private" ] || die "keygen gave the same value twice"

tmp=$(mktemp -d "$dir/.wrap.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# seal <target file> <secret name> <setting> <value>. printf is a shell builtin, so the value is in no process list
seal() {
  local out
  out=$tmp/${1##*/}
  printf 'apiVersion: v1\nkind: Secret\nmetadata:\n  name: %s\ntype: Opaque\nstringData:\n  %s: %s\n' "$2" "$3" "$4" |
    sops -e --filename-override "$1" --input-type yaml --output-type yaml /dev/stdin > "$out"
  local sealed
  sealed=$(< "$out")
  [[ $sealed == *'ENC['* ]] || die "$1 did not come out encrypted"
  [[ $sealed != *"$4"* ]] || die "$1 still holds the value in plain text"
}

seal "$public_file" blockone-exchange-public BLOCKONE_WEB_EXCHANGE_WRAP_PUBLIC "$public"
seal "$private_file" blockone-exchange-private BLOCKONE_WEB_EXCHANGE_UNWRAP_KEY "$private"
unset public private
mv "$tmp/${public_file##*/}" "$public_file"
mv "$tmp/${private_file##*/}" "$private_file"
echo "written and encrypted: $public_file"
echo "written and encrypted: $private_file"
