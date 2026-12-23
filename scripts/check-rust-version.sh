#!/usr/bin/env bash
# Assert a consumer's Cargo.toml `rust-version` equals the pinned rustc minor.
#
# usage: check-rust-version.sh <Cargo.toml> <rustc-version>
#   e.g. check-rust-version.sh Cargo.toml "$(rustc --version | cut -d' ' -f2)"
#
# `rust-version = "1.96"` against a 1.95 toolchain is not a build error, it is
# a manifest claim nobody checks (V32). nix-hk cannot see consumer manifests,
# so each consumer (itok, microlith) runs this in its own CI, inside its
# devShell, where `rustc` is the one from the pinned nixpkgs.
#
# Both the declared value and the toolchain are reduced to MAJOR.MINOR, so
# `"1.95"` and `"1.95.0"` both match rustc 1.95.x. A `rust-version` that is
# absent, inherited (`.workspace = true`) or unparsable fails: silence is not a
# match.
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: $0 <Cargo.toml> <rustc-version>" >&2
  exit 2
fi
manifest="$1"
rustc_ver="$2"

minor() { printf '%s' "$1" | sed -n 's/^\([0-9][0-9]*\.[0-9][0-9]*\)\(\.[0-9][0-9]*\)\{0,1\}$/\1/p'; }

# Only the [package] table counts (not [workspace.package]); the value may be
# indented and double- or single-quoted. `rust-version.workspace = true` does
# not match, so an inherited value leaves `declared` empty.
declared="$(awk '
  # Skip lines inside a multiline string (triple double or triple single quotes): not keys.
  ml != "" { if (index($0, ml)) ml = ""; next }
  { for (k = 1; k <= 2; k++) {
      d = (k == 1) ? "\"\"\"" : "\047\047\047"
      if (split($0, parts, d) % 2 == 0) { ml = d; break }
  } }
  /^[[:space:]]*\[/ { in_pkg =($0 ~ /^[[:space:]]*\[[[:space:]]*("package"|package)[[:space:]]*\][[:space:]]*(#.*)?$/); next }
  in_pkg && /^[[:space:]]*rust-version[[:space:]]*=/ {
    line = $0
    sub(/^[^=]*=[[:space:]]*/, "", line)
    q = substr(line, 1, 1)
    if (q == "\"" || q == "\047") {
      rest = substr(line, 2)
      end = index(rest, q)
      if (end > 0) { print substr(rest, 1, end - 1); exit }
    }
  }' "$manifest")"
if [ -z "$declared" ]; then
  echo "::error::no literal rust-version in $manifest (V32)" >&2
  exit 1
fi

want="$(minor "$rustc_ver")"
have="$(minor "$declared")"
if [ -z "$want" ] || [ -z "$have" ]; then
  echo "::error::unparsable version: rustc='$rustc_ver' rust-version='$declared'" >&2
  exit 1
fi

echo "rust-version=$declared rustc=$rustc_ver"
if [ "$want" != "$have" ]; then
  echo "::error::rust-version $declared != pinned rustc $rustc_ver ($manifest, V32)" >&2
  exit 1
fi
