#!/usr/bin/env bash
# Rewrites version and sha256 in Casks/macgc.rb from MacGC's public Sparkle appcast. Run by
# .github/workflows/update-macgc-cask.yml; it edits the file and never commits.
#
# The newest appcast item names the release. Its DMG is downloaded and must match the item's length and EdDSA
# signature (the public key every MacGC build ships as SUPublicEDKey) before its sha256 goes into the cask, so a
# tampered or truncated download can never be published here. The cask's own url, with the new version, must be the
# item's enclosure URL; anything else needs a re-rendered cask (scripts/cask.sh in the MacGC repo), not a bump.
#
# Environment (tests): APPCAST_URL, SPARKLE_PUBLIC_KEY, CASK, OPENSSL.
set -euo pipefail

APPCAST_URL=${APPCAST_URL:-https://macgc.pages.dev/appcast.xml}
SPARKLE_PUBLIC_KEY=${SPARKLE_PUBLIC_KEY:-jcuVi7CRbpUb7nUZfsnPFKecSHhRJ4TEkZVC/isJifo=}
CASK=${CASK:-Casks/macgc.rb}
OPENSSL=${OPENSSL:-openssl}

die() { echo "error: $*; $CASK is unchanged" >&2; exit 1; }
sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | awk '{print $1}'; }
[[ -f $CASK ]] || die "no $CASK"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

code=$(curl -sS -L --max-time 60 -o "$work/appcast.xml" -w '%{http_code}' "$APPCAST_URL") || die "could not fetch $APPCAST_URL"
case $code in
  200) ;;
  404 | 522 | 523) echo "no appcast at $APPCAST_URL yet (HTTP $code); nothing to do"; exit 0 ;;
  *) die "$APPCAST_URL answered HTTP $code" ;;
esac

# The item with the highest sparkle:version (the feed is newest first, but the build number is what Sparkle compares).
read -r version url length signature < <(python3 - "$work/appcast.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET

SP = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
best = None
for item in ET.parse(sys.argv[1]).getroot().iter("item"):
    enclosure = item.find("enclosure")
    build = item.findtext(SP + "version") or (enclosure.get(SP + "version") if enclosure is not None else None)
    short = item.findtext(SP + "shortVersionString") or (enclosure.get(SP + "shortVersionString") if enclosure is not None else None)
    if enclosure is None or not (build or "").isdigit() or not short:
        continue
    if best is None or int(build) > best[0]:
        best = (int(build), short, enclosure.get("url", ""), enclosure.get("length", ""), enclosure.get(SP + "edSignature", ""))
if best is None:
    sys.exit("error: the appcast has no item with a numeric sparkle:version and an enclosure")
print(*best[1:])
PY
) || die "could not read $APPCAST_URL"

[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "newest version '$version' is not MAJOR.MINOR.PATCH"
[[ $length =~ ^[0-9]+$ ]] || die "the enclosure length '$length' is not a number"
[[ -n $signature ]] || die "the enclosure has no sparkle:edSignature"
url_template=$(sed -n 's/^  url "\(.*\)"$/\1/p' "$CASK" | head -1)
[[ ${url_template//'#{version}'/$version} == "$url" ]] ||
  die "the appcast's enclosure $url is not the cask's url for $version ($url_template); re-render the cask"

curl -fsSL --max-time 900 -o "$work/macgc.dmg" "$url" || die "could not download $url"
[[ $(wc -c < "$work/macgc.dmg" | tr -d ' ') == "$length" ]] || die "$url is not the $length bytes the appcast says"
# Ed25519 over the whole file, as Sparkle signs it. The DER prefix wraps the raw 32-byte key as a SubjectPublicKeyInfo.
{ printf '\x30\x2a\x30\x05\x06\x03\x2b\x65\x70\x03\x21\x00'; printf '%s' "$SPARKLE_PUBLIC_KEY" | base64 -d; } > "$work/key.der"
printf '%s' "$signature" | base64 -d > "$work/sig.bin"
"$OPENSSL" pkeyutl -verify -pubin -keyform DER -inkey "$work/key.der" -rawin -in "$work/macgc.dmg" \
  -sigfile "$work/sig.bin" > /dev/null 2>&1 || die "$url does not verify with MacGC's EdDSA public key"
sha=$(sha256 "$work/macgc.dmg")

current_version=$(sed -n 's/^  version "\(.*\)"$/\1/p' "$CASK" | head -1)
current_sha=$(sed -n 's/^  sha256 "\(.*\)"$/\1/p' "$CASK" | head -1)
if [[ $current_version == "$version" && $current_sha == "$sha" ]]; then
  echo "$CASK is already at $version ($sha); nothing to do"
  exit 0
fi
sed -e "s/^  version \".*\"$/  version \"$version\"/" -e "s/^  sha256 \".*\"$/  sha256 \"$sha\"/" "$CASK" > "$work/cask.rb"
[[ $(grep -c "^  version \"$version\"$" "$work/cask.rb") == 1 && $(grep -c "^  sha256 \"$sha\"$" "$work/cask.rb") == 1 ]] ||
  die "the cask does not have exactly one version and one sha256 line"
cp "$work/cask.rb" "$CASK"
echo "bumped $CASK from ${current_version:-none} to $version, sha256 $sha (length and EdDSA signature verified)"
if [[ -n ${GITHUB_OUTPUT:-} ]]; then echo "version=$version" >> "$GITHUB_OUTPUT"; fi
