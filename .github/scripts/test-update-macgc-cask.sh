#!/usr/bin/env bash
# Tests update-macgc-cask.sh against a fixture appcast on 127.0.0.1, signed with a throwaway Ed25519 key: a newer
# release bumps version and sha256, and a missing feed, a current cask, a bad signature, a wrong length or a moved URL
# each leave the cask byte for byte as it was.
#   bash .github/scripts/test-update-macgc-cask.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
OPENSSL=${OPENSSL:-openssl}
export OPENSSL

T=$(mktemp -d)
SERVER_PID=""
cleanup() {
  if [[ -n $SERVER_PID ]]; then kill "$SERVER_PID" 2>/dev/null || true; fi
  rm -rf "$T"
}
trap cleanup EXIT
passed=0
ok() { passed=$((passed + 1)); echo "ok - $*"; }
fail() { echo "FAIL: $*" >&2; [[ -f $T/log ]] && sed 's/^/    /' "$T/log" >&2; exit 1; }
sha256() { if command -v sha256sum >/dev/null; then sha256sum "${1:--}"; else shasum -a 256 "${1:--}"; fi | awk '{print $1}'; }

mkdir -p "$T/www/download" "$T/www/empty"
python3 -u -m http.server 0 --bind 127.0.0.1 --directory "$T/www" > "$T/server.log" 2>&1 &
SERVER_PID=$!
port=""
for _ in $(seq 50); do
  port=$(sed -n 's/.*port \([0-9][0-9]*\).*/\1/p' "$T/server.log" | head -1)
  [[ -n $port ]] && break
  sleep 0.1
done
[[ -n $port ]] || fail "local HTTP server did not start"
HOST=http://127.0.0.1:$port

"$OPENSSL" genpkey -algorithm ed25519 -out "$T/key.pem" 2>/dev/null
SPARKLE_PUBLIC_KEY=$("$OPENSSL" pkey -in "$T/key.pem" -pubout -outform DER | tail -c 32 | base64)
export SPARKLE_PUBLIC_KEY
sign() { "$OPENSSL" pkeyutl -sign -inkey "$T/key.pem" -rawin -in "$1" | base64 | tr -d '\n'; }

head -c 40000 /dev/urandom > "$T/www/download/MacGC-9.0.2.dmg"
dmg=$T/www/download/MacGC-9.0.2.dmg
# feed <length> <signature> <url>: a two-item appcast, newest (9.0.2, build 12) first.
feed() {
  cat > "$T/www/appcast.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>MacGC</title>
    <item>
      <title>Version 9.0.2</title>
      <sparkle:version>12</sparkle:version>
      <sparkle:shortVersionString>9.0.2</sparkle:shortVersionString>
      <enclosure url="$3" length="$1" type="application/octet-stream" sparkle:edSignature="$2"/>
    </item>
    <item>
      <title>Version 9.0.1</title>
      <sparkle:version>11</sparkle:version>
      <sparkle:shortVersionString>9.0.1</sparkle:shortVersionString>
      <enclosure url="$HOST/download/MacGC-9.0.1.dmg" length="1" type="application/octet-stream" sparkle:edSignature="AAAA"/>
    </item>
  </channel>
</rss>
EOF
}
cask() {
  cat > "$T/macgc.rb" <<EOF
cask "macgc" do
  version "$1"
  sha256 "$2"

  url "$HOST/download/MacGC-#{version}.dmg"
  name "MacGC"
end
EOF
}
old_sha=$(printf 'old' | sha256)
new_sha=$(sha256 "$dmg")
good_sig=$(sign "$dmg")
length=$(wc -c < "$dmg" | tr -d ' ')
export CASK=$T/macgc.rb APPCAST_URL=$HOST/appcast.xml

run() { bash .github/scripts/update-macgc-cask.sh > "$T/log" 2>&1; }
unchanged() {
  local what=$1 why=$2
  cask 9.0.1 "$old_sha"
  cp "$CASK" "$T/before.rb"
  if run; then [[ -z $why ]] || fail "$what: succeeded"; else [[ -n $why ]] || fail "$what: failed"; fi
  [[ -z $why ]] || grep -qF -- "$why" "$T/log" || fail "$what: not refused with \"$why\""
  cmp -s "$CASK" "$T/before.rb" || fail "$what: the cask changed"
  ok "$what leaves the cask unchanged"
}

feed "$length" "$good_sig" "$HOST/download/MacGC-9.0.2.dmg"
cask 9.0.1 "$old_sha"
run || fail "bump"
if ! { grep -qx '  version "9.0.2"' "$CASK" && grep -qx "  sha256 \"$new_sha\"" "$CASK"; }; then
  fail "bump: not 9.0.2 with the DMG's sha256"
fi
grep -qx "  url \"$HOST/download/MacGC-#{version}.dmg\"" "$CASK" || fail "bump: the url line changed"
ok "a newer release bumps the fixture cask from 9.0.1 to 9.0.2 with the DMG's sha256"
cp "$CASK" "$T/bumped.rb"
run || fail "second run"
if ! { cmp -s "$CASK" "$T/bumped.rb" && grep -q "already at 9.0.2" "$T/log"; }; then fail "a current cask was rewritten"; fi
ok "a cask already at the newest release is left alone"

cask 9.0.2 "$old_sha"
run || fail "same version, other sha256"
grep -qx "  sha256 \"$new_sha\"" "$CASK" || fail "a stale sha256 for the same version was kept"
ok "a stale sha256 for the newest version is corrected"

APPCAST_URL=$HOST/empty/appcast.xml unchanged "no appcast yet (404)" ""
grep -q "nothing to do" "$T/log" || fail "404: no 'nothing to do'"
feed "$length" "$(sign "$T/server.log")" "$HOST/download/MacGC-9.0.2.dmg"
unchanged "a DMG that does not verify with the public key" "does not verify"
feed $((length + 1)) "$good_sig" "$HOST/download/MacGC-9.0.2.dmg"
unchanged "a DMG whose length is not the item's" "is not the"
feed "$length" "$good_sig" "$HOST/elsewhere/MacGC-9.0.2.dmg"
unchanged "an enclosure the cask's url does not produce" "re-render the cask"
feed "$length" "$good_sig" "$HOST/download/MacGC-9.0.2.dmg"
SPARKLE_PUBLIC_KEY=$("$OPENSSL" genpkey -algorithm ed25519 2>/dev/null | "$OPENSSL" pkey -pubout -outform DER | tail -c 32 | base64) \
  unchanged "a signature from another key" "does not verify"

echo "test-update-macgc-cask: $passed passed"
