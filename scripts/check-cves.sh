#!/usr/bin/env bash
# Assert the nixpkgs rev that flake.lock resolves to ships no version this
# repo has triaged as vulnerable.
#
# Issue #23: the lock sat on a nixpkgs shipping ruby 3.4.11 --
# CVE-2026-97229, RCE through a crafted regular expression, fixed in
# 3.3.13 / 3.4.12. Nothing here noticed; the pin-refresh loop moved past it
# days later as a side effect of its normal schedule. A security floor held
# only by luck is not a floor, so the triaged minimums live in this table and
# the `lint` job asserts them on every CI run.
#
# Floors are ratchets: append a row when a new CVE is triaged, never lower
# one. A version that does not compare as dot-separated numbers fails loudly,
# which for a security assertion is the safe direction.
#
# `jq` comes from the runner image (the lint job already uses it). The local
# hk.pkl gate deliberately does not run this script: it needs network (V36).
set -euo pipefail

cd "$(dirname "$0")/.."

rev="$(nix flake metadata --json | jq -r '.locks.nodes.nixpkgs.locked.rev')"
echo "nixpkgs rev: $rev" >&2

# attr|minimum|why
floors=(
  "ruby|3.4.12|CVE-2026-97229: RCE via crafted regex, fixed in 3.3.13 / 3.4.12 (#23)"
  "brotli|1.2.1|floor from the same triage batch as ruby (#23)"
)

# version_ge A B: true when A >= B, comparing dot-separated numeric fields.
# Both strings must be dot-separated numbers only; anything else (prerelease
# suffix, error text, empty) is rejected nonzero so the caller fails the
# floor. No mapfile, no `sort -V`: this has to run on a developer's Mac
# (bash 3.2, BSD sort) as well as on the Linux runner.
version_ge() {
  a="$1" b="$2"
  re='^[0-9]+(\.[0-9]+)*$'
  for v in "$a" "$b"; do
    [[ "$v" =~ $re ]] || {
      echo "version_ge: unsupported version '$v'" >&2
      return 1
    }
  done
  while :; do
    [ "$a" = "$b" ] && return 0
    a1="${a%%.*}" b1="${b%%.*}"
    [ "$a1" -lt "$b1" ] && return 1
    [ "$a1" -gt "$b1" ] && return 0
    case "$a" in *.*) a="${a#*.}" ;; *) a="" ;; esac
    case "$b" in *.*) b="${b#*.}" ;; *) b="" ;; esac
    a="${a:-0}" b="${b:-0}"
  done
}

rc=0
for floor in "${floors[@]}"; do
  attr="${floor%%|*}" rest="${floor#*|}"
  min="${rest%%|*}" why="${rest#*|}"
  ver="$(nix eval --raw "github:NixOS/nixpkgs/$rev#$attr.version")"
  if version_ge "$ver" "$min"; then
    echo "  ok          $attr $ver >= $min" >&2
  else
    echo "  VULNERABLE  $attr $ver < $min  ($why)" >&2
    rc=1
  fi
done

if [ "$rc" -ne 0 ]; then
  cat >&2 <<'EOF'

The locked nixpkgs ships a version below a triaged security floor. Either the
pin regressed -- move it (`nix flake update nixpkgs-lock`, or the pin-refresh
loop) -- or a floor is stale because the attribute moved (renamed, dropped, or
a new major line), in which case re-triage and update the row. Do not lower a
floor to get green.
EOF
  exit 1
fi
echo "locked nixpkgs clears all triaged security floors" >&2
