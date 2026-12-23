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

declared="$(sed -n 's/^rust-version[[:space:]]*=[[:space:]]*"\([^"]*\)".*$/\1/p' "$manifest" | head -n 1)"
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
