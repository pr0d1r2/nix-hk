# SPEC — nix-hk

## §G goal

Deliver current `hk` (v2.8.1) to **nixos 26.05** systems. 26.05 ships ⊥ hk (init landed master after branch-off) ∴ this repo IS the 26.05 hk provider.

Nix flake build for aarch64-darwin, x86_64-linux, aarch64-linux; push to cachix `pr0d1r2`; consumed prebuilt (`itok`, `microlith`, future, any 26.05 host), ⊥ local compile.

Built w/ rustc from same 26.05 pin (1.95.0) ∴ ∀ pr0d1r2 Rust repo → identical underlying deps, bumpable from **one** place (`nixpkgs-lock`).

## §C constraints

### upstream hk

- src: `github:jdx/hk` tag `v2.8.1` (released 2026-10-23). 1.x held at 1.58.1 until 2026-10-17 bc 2.0 removed v1 config = fleet-wide `hk.pkl` migration (#7). Moved bc per-repo state (jdx/hk#1705, fixes #1703) ships ONLY ∈ 2.7.0, ⊥ 1.x backport.
- 2.x evaluator (embedded `pklr`) = strict as `pkl` CLI. 1.58.1 accepted invalid Pkl: `///` doc comment before a mapping entry, `\`` escape. Consumers carrying those break on bump ∴ consumer PR fixes them (T47).
- 2.x stages fixed files ONLY ∈ `pre-commit`. `hk fix` & custom hooks ⊥ stage unless `stage = true`.
- per-repo state (2.7.0): `output.log` + `hk.log` ∈ `<git-dir>/hk/`, patches ∈ `<common-git-dir>/hk/patches/`; `core.sharedRepository` or outside repo → platform state dir. `HK_STATE_DIR` set → ALL state there (old behaviour).
- hk = Rust. `edition = 2024`, `rust-version = 1.94.0` → pinned rustc ! ≥ 1.94.0.
- pinned nixpkgs has **⊥ hk at all**. `hk: init at 1.48.0` landed nixpkgs master 2026-06-22, after `nixos-26.05` branch-off (~2026-05). `pkgs/by-name/hk/hk/package.nix` = 404 @ rev `9f78f44a`. Master recipe (1.54.0) = **template only**, ⊥ importable.
- build deps (master 1.54.0 recipe): nativeBuildInputs `pkg-config`, `installShellFiles`, `usage`; buildInputs `libgit2`, `openssl`; nativeCheckInputs `gitMinimal`. Two of those inert — see below.
- **libgit2 ! vendored.** `git2 = "0.21"` w/ feature `vendored-libgit2`; `libgit2-sys 0.18.7+1.9.6` demands `libgit2 >= 1.9.6, < 1.10.0`. Pin ships **1.9.3**, nixpkgs master **1.9.4** → system link IMPOSSIBLE both places. Upstream recipe's `buildInputs.libgit2` = vestigial; nothing sets `LIBGIT2_NO_VENDOR` ∴ nixpkgs already vendors, silently. Measured: `LIBGIT2_NO_VENDOR=1` → hard panic `no compatible system libgit2 could be found`.
- **openssl inert too.** hk `Cargo.lock` has ⊥ `openssl-sys`, ⊥ `native-tls`. TLS = rustls (`rustls-platform-verifier`, `hyper-rustls`, `reqwest 0.13`). Built binary: ⊥ dynamic `libgit2`/`libssl`/`libcrypto` (otool). `buildInputs.openssl` = cargo-cult, drop.
- **measured minimal build** (T40, aarch64-darwin): `cargo` + `rustc` alone → `cargo build --release --bin hk` succeeds, 2m30s. ⊥ `pkg-config`, ⊥ `cmake`, ⊥ `libgit2`, ⊥ `openssl`, ⊥ `usage` needed. `aws-lc-sys` (rustls provider, pulls `cmake 0.1.58` crate) builds via its `cc` path, ⊥ cmake binary.
- **generated pkl ∉ tarball.** `pkl/Builtins.pkl` + `pkl/builtins_meta.json` gitignored upstream (`mise run pkl:gen` → `scripts/gen_builtins.py`). Missing → build.rs embeds EMPTY pkl package (hk fetches own schema over network @ run time) & `BUILTINS_META` has ⊥ project indicators (`hk init` detects nothing). Build still green ∴ silent. Measured on 2.7.0: 12 `cli::init::detector` tests fail w/o them.
- ∴ `preBuild` runs `python3 scripts/gen_builtins.py`; `HK_REQUIRE_EMBEDDED_PKL=1` → missing module = build failure. Measured: ⊥ preBuild → `these pkl modules are missing: Builtins.pkl`; ⊥ `pkl` → `FileNotFoundError: ... 'pkl'`. Runtime closure = hk + libiconv, ⊥ python3, ⊥ pkl.
- sandbox test env (2.7.0): `HOME` read-only → cache tests fail (`Read-only file system`); cwd ⊥ repo → `step_context` tests fail (`failed to find git repository`). ∴ `preCheck` sets `HOME=$(mktemp -d)` + `git init -q`, ⊥ skips.
- ∴ derivation inputs, settled by sandbox build: nativeBuildInputs `installShellFiles` + **`usage`** + `python3` + `pkl` (build-time only); nativeInstallCheckInputs `versionCheckHook`; nativeCheckInputs `gitMinimal`; buildInputs **∅**.
- `usage` looked droppable, is NOT. `hk completion bash|fish|zsh` execs `usage` binary @ postInstall → `installShellCompletion` wrote 3 zero-size files & aborted. Plain `cargo build` ⊥ reach postInstall ∴ minimal-build measurement missed it. Lesson: measure the phase, ⊥ the compile.
- build script = `build = "build/mod.rs"` (⊥ root `build.rs`). build-deps `codegen 0.3`, `indexmap 2`, `serde 1`, `serde_json 1`, `toml 1`. Ran offline ✓. Vendored libgit2 C source ships inside crate ∴ V8 holds.
- upstream hk ships own `default.nix` + `flake.nix` (unstable + flake-utils). Same 8-test skip list as nixpkgs recipe → T8 list corroborated by 2 sources. Same inert `libgit2`/`openssl`. ⊥ consume upstream flake: 2 extra inputs, unstable nixpkgs, breaks V18.
- nixpkgs master reached `hk 1.55.0` 2026-08-13 ∴ unstable now ships our version. ⊥ change anything: 26.05 still has ⊥ hk & never will (stable takes backports, ⊥ new inits).
- **⊥ pull unstable for one package.** 2nd nixpkgs input → hk built against unstable stdenv/rustc/glibc → closure shares ⊥ with the 26.05 host, i.e. a parallel toolchain chain dragged in for one 65 MiB binary. Also the path multiplicity nixpkgs-lock's leaf rule exists to stop (8-16x, 522,910-byte lock, documented there). Breaks V18, forks the rev, kills ∀ cache hit (different rev = different store path). Building from our own pin = 1 closure, 1 toolchain, 1 bump point, cached.

### pin graph

```
nixpkgs-lock ──> nix-hk ──┐
             └──> itok, microlith <┘
```

- `github:pr0d1r2/nixpkgs-lock` — exists. Tracks `nixos-26.05`, rev `9f78f44a87948854445dae0b6bf82b2e87e4efb5`, ~80 consumers, auto-bumped by hallucinogen `pin-refresh` loop. **Sole** pin authority.
- nixpkgs-lock = provider ∴ LEAF (its rule #17: provider ⊥ consume graph it feeds). 1 input, vendored guardrails.
- `nix-hk` (this repo) — **1 input**: `nixpkgs-lock`. `nixpkgs.follows = "nixpkgs-lock/nixpkgs"`. Mirrors nixpkgs-lock's anti-path-multiplicity rule (extra inputs → lock > 500KB).
- nix-hk ⊥ provider of nixpkgs ∴ leaf rule ⊥ apply here; consuming nixpkgs-lock is the intended edge.
- consumers (`itok`, `microlith`) — 2 inputs: `nixpkgs-lock` + `nix-hk`, latter `follows` former.
- ⊥ re-export of hk by nixpkgs-lock. Would close cycle nix-hk ↔ nixpkgs-lock → eval error + break leaf rule. Cost = consumers wire 2 inputs.
- cachix reuse ! same nixpkgs rev ∀ repos. Rev drift = different store path = silent miss.
- ~~`nixpkgs-rust-lock` intermediate layer~~ dead. ⊥ repo, ⊥ needed: 26.05 ships the toolchain directly.

### rust toolchain

- rustc ∈ pinned nixpkgs = **1.95.0** (`compilers/rust/1_95.nix` @ rev `9f78f44a`). Sole toolchain source ∀ fleet.
- ⊥ rust-overlay, ⊥ fenix, ⊥ `rust-toolchain.toml`, ⊥ 2nd nixpkgs input. One input, one closure.
- 1.95.0 ≥ 1.94.0 → hk MSRV satisfied (V17 holds).
- escape hatch, ⊥ paid now: if future rustc genuinely lands ahead of stable → rust-overlay as 2nd input w/ `nixpkgs.follows`.

### consumer toolchain drift (out-of-repo, tracked)

- `itok` & `microlith` declare `rust-version = "1.96"` today. Accident of old pin `241313f4` (rustc 1.96.1), ⊥ real floor — itok's own manifest cites evidenced floor `Option::is_none_or` = **1.82**.
- ∴ both → `rust-version = "1.95"`. Editions diverge: itok `2021`, microlith `2024` → unify `2024`.
- ⊥ push 1.96 into nixos-26.05: stable branch freezes major versions; 1.95→1.96 = mass rebuild, rejected outside security fixes.
- **policy**: ∀ repo consuming nix-hk ! declare `rust-version = "1.95"` ≡ pinned rustc. Decided 2026-08-14.
- V20/V32 currently **⊥ enforced**. `assert-pins` checks THIS repo only (rev ≡ nixpkgs-lock, rustc ≡ 1.95.x). ⊥ job anywhere reads a consumer's `Cargo.toml` ∴ itok & microlith sit at `1.96` against a 1.95 pin & nothing fails. Same silent shape as the 1.96-vs-1.91 gap. Gate ships w/ T26/T27, ∈ each consumer's CI.
- crate-pin drift (`blackbox/Cargo.toml` pins `microlith = "0.5"`, local `0.6.0`) ∉ this repo. Governed pins → `set-and-setting` or accepted. Died with nixpkgs-rust-lock; problem outlives its mechanism.

### build & CI

- systems tiered:
  - declared = **4**: `aarch64-darwin`, `x86_64-darwin`, `x86_64-linux`, `aarch64-linux`. Matches nixpkgs-lock.
  - tier-1 = **3**: `aarch64-darwin`, `x86_64-linux`, `aarch64-linux`. CI builds, tests, pushes cachix.
  - tier-2 = `x86_64-darwin`. Eval ! pass ∀ CI. Build ⊥ CI-verified, ⊥ cachix. Owner builds locally on Intel Mac.
- tier-2 rationale: GH Intel runner = `macos-13` only, retiring. ⊥ spend CI on it; ⊥ amputate the platform either.
- flake pure eval. ⊥ IFD. `flake.lock` committed.
- cachix push from GitHub Actions on `main` only. Fork PRs have ⊥ secret.
- aarch64-linux built native on `ubuntu-24.04-arm` runner; ⊥ qemu, ⊥ cross.
- cachix cache = `pr0d1r2` (shared ∀ ecosystem repos).
- **`nixConfig` inert for untrusted users.** Measured: `nix build` warns `ignoring untrusted substituter 'https://pr0d1r2.cachix.org', you are not a trusted user` → builds from source, ⊥ error. Flake `nixConfig` ⊥ enough; consumer ! ∈ `trusted-users` ∈ `/etc/nix/nix.conf` (or substituter set system-wide). README ! say so, else V6 "fetched ⊥ built" fails silently on every fresh machine.

## §I interfaces

- input (this repo):
  ```nix
  inputs = {
    nixpkgs-lock.url = "github:pr0d1r2/nixpkgs-lock";
    nixpkgs.follows = "nixpkgs-lock/nixpkgs";
  };
  ```
- flake: `packages.<sys>.hk` → hk 2.8.1 derivation
- flake: `packages.<sys>.default` ≡ `packages.<sys>.hk`
- flake: `overlays.default` → adds `pkgs.hk`
- flake: `checks.<sys>.hk` → build + test suite
- flake: `devShells.<sys>.default` → hk + nix gates from pinned nixpkgs
- consumer (`itok`, `microlith`):
  ```nix
  inputs = {
    nixpkgs-lock.url = "github:pr0d1r2/nixpkgs-lock";
    nixpkgs.follows = "nixpkgs-lock/nixpkgs";
    nix-hk.url = "github:pr0d1r2/nix-hk";
    nix-hk.inputs.nixpkgs-lock.follows = "nixpkgs-lock";
  };
  ```
- cachix: substituter `https://pr0d1r2.cachix.org`, key `pr0d1r2.cachix.org-1:NfWjbhgAj41byXhCKiaE+av3Vnphm1fTezHXEGsiQIM=` (literal, read from nixpkgs-lock `flake.nix` `nixConfig`)
- env: `CACHIX_AUTH_TOKEN` ! set in repo secrets. ! **per-cache token w/ WRITE** on `pr0d1r2` (`app.cachix.org/cache/pr0d1r2/settings/authtokens`), ⊥ personal token. Wrong scope → `403 You're not authorized to access binary cache pr0d1r2`, push fails, job stays green
- ⊥ workflow pushes a branch or opens a PR. repo setting "Allow GitHub Actions to create and approve pull requests" OFF by intent; bumps arrive by hand or from the loop (B9)
- cmd: `nix build .#hk` → `result/bin/hk`
- cmd: `nix run .#hk -- --version` → stdout `hk 2.8.1`
- cmd: `nix flake check --all-systems` → exit 0. Bare `nix flake check` ⊥ sufficient: silently omits systems the runner ⊥ build (`warning: The check omitted these incompatible systems: …`) ∴ tier-2 rots green
- ci: `.github/workflows/build.yml` matrix {ubuntu-24.04, ubuntu-24.04-arm, macos-latest}

## §V invariants

- V1: `nix run .#hk -- --version` → contains `2.8.1`
- V2: ∀ sys ∈ {aarch64-darwin, x86_64-linux, aarch64-linux} → `packages.<sys>.hk` evals & builds
- V3: `srcHash` & `cargoHash` = real literal sha256. ⊥ `lib.fakeHash` on `main`
- V4: `flake.lock` committed & `nix flake check` pass in CI
- V5: cachix push ∀ sys on `main` push only. PR ⊥ push
- V6: consumer w/ substituter configured → hk fetched, ⊥ `building '/nix/store/...hk...drv'` in log
- V7: derivation asserts version at install (`versionCheckHook`) → mismatch = build fail, ⊥ silent wrong binary
- V8: ⊥ IFD, ⊥ `--impure`, ⊥ network in build phase
- V9: `doCheck = true`. Skip list = ∅ since 2.7.0 (T48). Any future skip ∈ `checkFlags` w/ inline reason. ∀ skip ! name a test that EXISTS in `.#hk.src` — `--skip=<gone>` is accepted silently ∴ CI asserts (`scripts/check-skips.sh`)
- V10: push filter uploads own paths only; ⊥ mirror whole nixpkgs closure
  - measured: hk narinfo `References: …-libiconv-113` only, that dep ∉ our cache (`nix copy --from` alone fails on it). Deps come from `cache.nixos.org` ∴ V10 holds & consumers ! keep both substituters
- V11: ~~own pinned nixpkgs rev~~ superseded by V17, V18
- V12: ~~inputs ≡ {nixpkgs-lock}~~ restored as V18
- V13: nixpkgs rev ≡ ∀ ecosystem repo (nixpkgs-lock, nix-hk, consumers). CI assert equality; drift → fail loud, ⊥ silent cache miss
- V14: this repo ships hk only. Toolchain pkgs ∉ here
- V15: ∀ ecosystem repo → push same cache `pr0d1r2`
- V16: ~~bump order lock→nix-hk→rust-lock→consumers~~ superseded by V22
- V17: rustc ∈ pinned nixpkgs ! ≥ 1.94.0. CI assert
- V18: `flake.nix` inputs ≡ {`nixpkgs-lock`}. ⊥ direct nixpkgs URL, ⊥ 2nd input
- V19: ~~nixpkgs-rust-lock ⊥ input nix-hk (cycle guard)~~ dead w/ that repo. Cycle prevention now = nixpkgs-lock's leaf rule #17, enforced there; nix-hk ⊥ provider ∴ ⊥ apply
- V20: ∀ pr0d1r2 Rust repo → same nixpkgs rev ∴ same toolchain. Toolchain = whatever pinned nixpkgs ships, ⊥ union repo. Single bump entry = `nixpkgs-lock`
- V21: ~~shared crate pins + MSRV ∈ lib.rustPins~~ dead w/ nixpkgs-rust-lock
- V22: bump order ! `nixpkgs-lock` → `nix-hk` → consumers (3 hops). Consumer refresh before upstream push = cold cache
- V23: declared systems ≡ 4 (incl `x86_64-darwin`). ≡ nixpkgs-lock set
- V24: `nix flake check`/eval ! pass ∀ 4. CI build+test+push ≡ tier-1 3. `x86_64-darwin` build ⊥ gated, ⊥ pushed — breakage there ⊥ block `main`
- V25: ⊥ silent tier-2 claim. README states `x86_64-darwin` = local-build, uncached
- V26: ~~governed crate → `=X.Y.Z`~~ dead w/ nixpkgs-rust-lock
- V27: ~~sync script `--check` in CI~~ dead w/ nixpkgs-rust-lock
- V28: ~~lib.rustPins sole writer~~ dead w/ nixpkgs-rust-lock
- V29: ~~governed set explicit & closed~~ dead w/ nixpkgs-rust-lock
- V30: ~~exact-pin bump = loop's job~~ dead w/ nixpkgs-rust-lock
- V31: rustc used ≡ rustc ∈ pinned nixpkgs (**1.95.x**). ⊥ rust-overlay, ⊥ fenix, ⊥ `rust-toolchain.toml`, ⊥ 2nd nixpkgs. CI assert exact minor
- V32: ∀ fleet Rust repo → `Cargo.toml` `rust-version` ≡ pinned rustc minor (**`1.95`** today). Drift = gate fail. Gate ! live ∈ each consumer's CI — nix-hk ⊥ see consumer manifests. ⊥ enforced yet (T26/T27); until then V32 = intent, ⊥ mechanism
- V33: libgit2 vendored. ⊥ `LIBGIT2_NO_VENDOR`, ⊥ `libgit2` ∈ buildInputs. If a future pin ships libgit2 satisfying `libgit2-sys` req, switching = deliberate change + measured, ⊥ assumed
- V34: `buildInputs`/`nativeBuildInputs` ≡ measured need. ∀ entry ! justified by a build failure without it. ⊥ copy upstream recipe unverified
- V35: `main` build → ∀ tier-1 path ∈ cachix, asserted by querying `<hash>.narinfo` ≡ 200 from a **separate job** (`needs: build`). `cachix-action` pushes in its POST step & logs 403/failures WITHOUT failing the job ∴ neither a green build nor a green push step is evidence of a populated cache
- V36: local gate = `hk.pkl` (schema vendored `pkl/Config.pkl`, ⊥ network). Steps: shellcheck `scripts/*.sh`, actionlint, `check-skips.sh` (∩ `build.yml`) + nixfmt, statix (local only, ⊥ CI). ∀ step cmd ∈ this flake's devShell ∴ ⊥ 2nd input (V18). ⊥ `lefthook.yml`, ⊥ scaffolded `ci.yml` (B10-B13). `hk check --all` green on `main`
- V37: `flake.lock`'s nixpkgs ships versions ≥ every floor ∈ `scripts/check-cves.sh` (today: ruby ≥ 3.4.12 = CVE-2026-97229, brotli ≥ 1.2.1). `lint` job asserts; local gate ⊥ run it (needs network, V36). New triaged CVE → append a floor row, ⊥ lower one

## §T tasks

id|status|task|cites
T1|x|repo skeleton: `flake.nix`, `.gitignore`, `README.md`|V2
T2|x|`pkgs/hk/package.nix` from nixpkgs **master** 1.54.0 recipe (⊥ in pinned nixpkgs), bump tag `v1.55.0`, drop inert `libgit2`+`openssl` buildInputs|V1,V3,V33,V34
T3|x|resolve real `srcHash` (nix-prefetch github v1.55.0)|V3
T4|x|resolve real `cargoHash` (fakeHash → build → read expected)|V3
T5|x|aarch64-darwin builds clean. ⊥ apple frameworks needed, ⊥ libgit2/openssl in closure (0 refs). 65.0 MiB|V2,V33
T6|x|flake outputs: packages, overlays.default, devShells, checks|I.flake,V2,V8
T7|x|`versionCheckHook` + `versionCheckProgramArg = "--version"`|V1,V7
T8|x|skip list ported (corroborated by nixpkgs recipe + upstream `default.nix`). Sandbox run: 244 passed, 0 failed, 8 filtered|V9
T9|x|shell completions install (bash/fish/zsh) via `installShellFiles`|I.flake
T10|x|single input `nixpkgs-lock` + `nixpkgs.follows`, commit `flake.lock`|V4,V18
T11|x|cachix live, per-cache WRITE token set, ∀ 3 tier-1 paths pushed & signed w/ expected key|I.env,V15
T12|x|`.github/workflows/build.yml` 3-runner matrix, native builds|V2,V5
T13|x|cachix push: `main` only, `skipPush` on PR, `pushFilter` own paths|V5,V10
T14|x|`nix flake check --all-systems` in CI. Bare form silently skips foreign systems ∴ `--all-systems` mandatory|V4,V24
T15|x|`nixConfig` substituter + pubkey in own `flake.nix`|I.consumer
T16|x|README: pin graph + consumer wiring + `trusted-users` trap|V6,I.consumer
T17|~|cache serves real content: narinfo 200 + `Sig: pr0d1r2.cachix.org-1:` ∀ 3 sys, NAR downloaded (8439655 B ≡ `FileSize`). `Deriver` ≡ locally-built drv `jivj3chhapnrj9x8pnk6kzx8vxnymv58` ∴ paths ≡ across CI & local. Left: true daemon substitution (`nix build --max-jobs 0`) — blocked on owner ∈ `trusted-users`|V6
T41|x|`verify-cache` job green on `main`, added to required checks|V35
T42|x|`scripts/check-skips.sh` asserts ∀ skip → `fn <name>` ∈ `.#hk.src`. Wired into `lint` job. Negative-tested: bogus skip → exit 1|V9
T43|x|CI `lint` job: shellcheck + actionlint + skip validator|—
T19|x|`upstream.yml` cron `20 6 * * *` + `scripts/bump-hk.sh` (resolves both hashes, builds; red when a newer hk exists, ⊥ PR since 2026-10-17, B9). `--force` mode verified: hashes reproduce, ⊥ diff|—
T20|x|dead: `nixpkgs-rust-lock` repo never created, layer removed|—
T21|x|dead w/ T20|—
T22|x|dead: cycle guard superseded by nixpkgs-lock leaf rule #17|V19
T23|x|CI assert nixpkgs rev ≡ nixpkgs-lock rev. Tested local: both `9f78f44a` ✓|V13
T24|x|folded into T38 — asserting 1.95.x implies ≥ 1.88.0|V17,V31
T25|x|`docs/RUNBOOK.md`: bump order, new-release flow, rustc moves, cache-failure triage|V22
T26|.|itok migrate: drop rev `241313f4…`, 2 inputs, hk from nix-hk, `rust-version = "1.95"`, edition `2024`, **+ CI assert `rust-version` ≡ pinned rustc**|V6,V32,I.consumer
T27|.|microlith migrate: same, `rust-version = "1.95"`, **+ same CI assert**|V6,V32,I.consumer
T28|x|decided: declare 4 sys, CI/cache tier-1 3, `x86_64-darwin` tier-2 eval-only|V23,V24
T33|x|eval-only job for x86_64-darwin. Local run: ∀ 4 sys eval clean|V24
T34|x|README tier table: which sys cached, which built local|V25
T29|x|decided: crate-pin governance ∉ this repo (→ set-and-setting or accepted drift)|—
T30|x|nix-hk devShell consumes pinned-nixpkgs gates, dogfoods own hk|I.flake,V20
T31|x|dead: bootstrap swap unneeded, `nixpkgs-lock` is the final input|V18
T32|x|~~`update-pins.yml` cron `50 6 * * *`, builds against new pin before opening PR~~ dropped 2026-10-17: pin refresh = hallucinogen loop (`pin-refresh`, topic `hallucinogen-tended`), as pklith #15|V22
T35|x|dead: itok publish decision was crate-pin governance|—
T36|x|dead as standalone; edition unify folded into T26|—
T37|x|dead: `blackbox` microlith drift ∉ this repo|—
T38|x|CI assert pinned rustc ≡ 1.95.x. Tested local: `rustc 1.95.0` ✓|V31
T39|x|proved hk 1.55.0 + itok (`--all-features`) + microlith compile on rustc 1.95.0 (aarch64-darwin). `hk --version` → `hk 1.55.0`|V31,V32
T40|x|measured: cargo+rustc alone build hk. ⊥ cmake, ⊥ pkg-config, ⊥ libgit2, ⊥ openssl. Encoded §C|V34
T46|x|hk 2.7.0: per-repo state upstream (jdx/hk#1705) supersedes local wrapper (#9, closed unmerged). pkl generated ∈ preBuild, `HK_REQUIRE_EMBEDDED_PKL=1`, sandbox HOME + git repo ∈ preCheck. Full suite ✓ aarch64-darwin|V1,V34
T47|x|consumers on hk 2.7.0: sherd#135, itok#65, microlith#106, pklith#57. ∀: strict-Pkl fix commit (valid on 1.58.1 too) + 2.7.0 `Config.pkl` + `stage = true` on `fix`/`refresh`. consumer `nix-hk` follows ITS OWN `nixpkgs-lock` ∴ nix-hk alone → hk rebuilt vs old nixpkgs (`7axazlw3…`, ⊥ cached); nix-hk + nixpkgs-lock together → cached `8gc7idcn…` (measured sherd). Full gate ✓ ∀ 4 under 2.7.0, CI ✓ ∀ PR|V1
T48|x|dropped all 8 inherited skips (nixpkgs recipe + upstream `default.nix`). Measured 2.7.0 w/ generated pkl (B7) + preCheck env: 842 passed, 0 failed, 0 filtered (aarch64-darwin). All 8 pass once generated pkl present; whether empty `BUILTINS_META` was their original failure ⊥ measured (stated reason was "detect toolchains on the host"). `check-skips.sh` accepts ∅, still fails on unparsable `--skip=`|V9
T49|.|rest of fleet on hk 2.7.0. Loop-tended (topic `hallucinogen-tended`) → issues: xenolith#55, characterminator#21, rekall#43. Untended → by hand: congestimancer, pipelith, claudinix. nix-fakecloud ⊥ `hk.pkl` ∴ ⊥ target. Measured per repo before filing: 1.58.1 schema refused by 2.7.0 (`union property 'command' has no selected default`); characterminator (8) & rekall (377) `///` lines before entries/properties ⊥ valid Pkl. Loop pin refresh bumps ∀ inputs incl nix-hk, accepts on devShell eval only ∴ w/o this the gate breaks on the next pin PR|V1
T50|x|`hk.pkl` + vendored `pkl/Config.pkl`; devShell += shellcheck, actionlint. `hk check --all` → 5/5 ✓ (aarch64-darwin). Gives the loop's merge gate a manifest it can run here (B14)|V36
T51|x|#23: lock sat on ruby 3.4.11 (CVE-2026-97229); pin-refresh moved past it before any check existed (nixpkgs-lock `0573162` → nixpkgs `02c2b5b`, ruby 3.4.12, `nix flake update nixpkgs-lock` = no-op). `scripts/check-cves.sh` floor table + `lint` step keeps it from regressing silently. ruby ∉ hk closure (V10) ∴ ⊥ override, ⊥ vulnix whitelist|#23,V37

## §B bugs

id|date|cause|fix
B1|2026-08-13|§C claimed "nixpkgs links system `libgit2`, keep that path". False: `libgit2-sys 0.18.7+1.9.6` needs `>= 1.9.6`, pin has 1.9.3, master 1.9.4 → vendored is only path. Would have shipped a derivation that ⊥ build|V33
B2|2026-08-13|§C listed `openssl` buildInput copied from upstream recipe. hk = rustls, ⊥ `openssl-sys` ∈ lock, binary links neither. Dead closure weight|V34
B3|2026-08-13|First `main` CI run green, cache still empty (404). `cachix-action` no-ops on empty `authToken`, exits 0 → push step ⊥ evidence. V6 would read satisfied while ∀ consumer rebuilds from source|V35
B4|2026-08-13|V35 assert placed INSIDE build job → runs @ 07:22:40, cachix post-push @ 07:22:41 ∴ 404 even when push would succeed. Own bug. ∴ moved to `verify-cache` job, `needs: build`|V35
B5|2026-08-13|Token set but scoped wrong → `403 Forbidden` ∀ push, `Post Run cachix-action` STILL reported success. Silent-empty-cache confirmed real, ⊥ hypothetical|V35
B6|2026-10-15|hk state global ∀ repo: `output.log` from repo B shown after repo A's pre-push failure; patch rotation by cwd-basename prefix deleted other repos' backups. Upstream design. Local wrapper (#9) dropped: fixed upstream ∈ 2.7.0 (jdx/hk#1705)|—
B7|2026-10-17|Built hk ⊥ generated pkl (`Builtins.pkl`, `builtins_meta.json` gitignored upstream ∴ ∉ tag tarball): empty embedded pkl package, `hk init` detects nothing, build green. 1.58.1 tag tarball ALSO lacks both (inspected) ∴ every hk this repo shipped had it|V34
B8|2026-10-17|`upstream.yml` green daily, ⊥ PR. `./scripts/bump-hk.sh | tee -a "$GITHUB_OUTPUT"` under default `bash -e {0}` (⊥ pipefail): 2.x build failed (18 tests), tee exit 0 → step green, `NEW_VERSION` unset → PR step skipped. 5 runs inspected 2026-10-12..16: `Cannot build hk-2.7.0.drv`, conclusion success|`shell: bash` (pipefail) on the bump step
B9|2026-10-17|`upstream.yml` & `update-pins.yml` pushed a branch per new version, then `gh pr create` was refused (Actions may not open PRs here, by intent) ∴ branch w/o PR; both keyed idempotency on the branch ∴ ∀ later run "nothing to do". left 7 orphan `upstream/hk-*` (1.56.0..2.1.0) & 43 `pins/nixpkgs-*`. #13 keyed on an open PR & called the setting a requirement: wrong, the setting stays off|`update-pins.yml` dropped (loop); `upstream.yml` detection only, `contents: read`, red on a newer hk
B10|2026-10-17|`ci.yml` (scaffolded) ran `nix build .#setting` + `sync-setting` pre-step in all 3 jobs; this flake has no `packages.setting` (only `hk`/`default`) & gitignores no materialized configs → `build-linux` red: `does not provide attribute packages.x86_64-linux.setting`|dropped the sync step from `ci.yml` (nothing to sync)
B11|2026-10-17|`ci.yml` (scaffolded) ran `nix-lefthook-ci-action`, which execs `lefthook` + `lefthook-*` linters inside devshell `default`; this flake's devshell has only hk/nixfmt/statix → `lefthook: command not found` (exit 127), `build-linux` red even after B10. Scaffold assumed the fleet `setting` flake, which this repo is not|removed `ci.yml`; `build.yml` already builds ∀ tier-1 system and runs `nix flake check --all-systems`
B12|2026-10-17|`lefthook.yml` (scaffolded) left behind by B11: ∀ 41 commands exec `lefthook-*` binaries ∉ devshell & ∉ pinned nixpkgs, ⊥ `lefthook` itself ∈ devshell, ⊥ CI runs it. Targets ∉ repo (`flake/apps/default.nix`, `justfile`, changelog) ∴ `lefthook install` → every commit/push exit 127. Providing them = `setting` flake input ∴ ⊥ V18. Gate claimed, ⊥ gate|removed `lefthook.yml`; gates = `build.yml` (build ∀ tier-1, `flake check --all-systems`, shellcheck + actionlint, skip validator, pin asserts)
B13|2026-10-23|bootstrap commit (`mkScaffold`) re-added `ci.yml` + `lefthook.yml`, the files B10–B12 removed → `build-linux` red again: `flake does not provide attribute packages.x86_64-linux.setting` (Sync materialized configs). Same cause: scaffold assumes the fleet `setting` flake, which this repo is not (V18)|removed `ci.yml` and `lefthook.yml` again; `build.yml` is the gate. Re-scaffolding must skip these two files
B14|2026-12-05|after B13 `main` had ⊥ guardrail manifest (⊥ `lefthook.yml`, ⊥ `hk.pkl`) ∴ the loop refused to merge any PR here (no enforced checks) & #24 sat blocked. Cause: only gate offered was the fleet scaffold, which needs the `setting` flake (V18 forbids)|added `hk.pkl` running devShell tools only (V36, T50)
B15|2026-12-06|#23 filed against pin `c56a87d` (ruby 3.4.11, CVE-2026-97229, CVSS 10.0). Nothing asserted what versions the pin ships ∴ the fix arrived only when the pin-refresh loop happened to move past it days later. ∴ triaged version floors asserted in CI (V37), ⊥ luck|V37,T51
