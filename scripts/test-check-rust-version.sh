#!/usr/bin/env bash
# Self-test for check-rust-version.sh: match and mismatch cases, edition-agnostic.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

run() { # <manifest-body> <rustc> <expect-exit 0|1>
  printf '%s\n' "$1" > "$tmp/Cargo.toml"
  rc=0
  ./check-rust-version.sh "$tmp/Cargo.toml" "$2" >/dev/null 2>&1 || rc=$?
  if [ "$rc" -ne "$3" ]; then
    echo "FAIL: [$1] rustc $2 expected exit $3, got $rc" >&2
    exit 1
  fi
}

pkg='[package]
edition = "2024"'
run "$pkg
rust-version = \"1.95\"" 1.95.0 0
run "$pkg
rust-version = \"1.95.0\"" 1.95.2 0
run "$pkg
rust-version = \"1.96\"" 1.95.0 1
run "$pkg
rust-version = \"1.94\"" 1.95.0 1
run "$pkg" 1.95.0 1
run "$pkg
rust-version.workspace = true" 1.95.0 1
run "$pkg
rust-version = \"1.95\"" garbage 1
run "$pkg
rust-version = \"1.95.garbage\"" 1.95.0 1
run "$pkg
rust-version = \"1.95.\"" 1.95.0 1
run "$pkg
  rust-version = '1.95'" 1.95.0 0
run "$pkg
rust-version = '1.96'" 1.95.0 1
run "[workspace.package]
rust-version = \"1.95\"
$pkg
rust-version = \"1.96\"" 1.95.0 1
run "[workspace.package]
rust-version = \"1.95\"
$pkg
rust-version.workspace = true" 1.95.0 1
run "[workspace.package]
rust-version = \"1.95\"
$pkg
rust-version = \"1.95\"" 1.95.0 0
run "[ package ]
rust-version = \"1.95\"" 1.95.0 0
run "[\"package\"]
rust-version = \"1.95\"" 1.95.0 0
run "$pkg
description = '''
rust-version = \"1.95\"
'''
rust-version = \"1.96\"" 1.95.0 1
run "$pkg
description = \"\"\"
rust-version = \"1.96\"
\"\"\"
rust-version = \"1.95\"" 1.95.0 0
echo "ok"
