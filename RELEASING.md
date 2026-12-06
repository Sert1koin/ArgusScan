# Releasing ArgusScan

Reproducible process for publishing `argus` binaries through GitHub Releases.

Everything below is **manual and explicit**: tagging and pushing are never
automated from a local script, and a release is only published when a tag is
pushed (or the workflow is started by hand).

---

## Versioning

Semantic versioning, tags prefixed with `v`:

```
v0.2.0   v0.2.1   v0.3.0   v1.0.0
```

The tag **must** match `version` in `Cargo.toml`. The `guard` job in the release
workflow fails the build if they disagree, so a mismatched tag can never produce
mislabeled binaries.

---

## Release checklist

### 1. Prepare

```bash
cd /path/to/ArgusScan
git switch main
git pull --ff-only
```

Bump the version in `Cargo.toml` (and `cargo update -p argusscan` if the lock
file needs to follow), then commit:

```bash
git add Cargo.toml Cargo.lock
git commit -m "Bump version to 0.3.0"
```

### 2. Verify locally

```bash
cargo fmt --check
cargo check --locked
cargo test --locked
cargo build --release --locked
```

### 3. Verify the release artifact locally

Same target, same flags, same `--locked` as CI:

```bash
rustup target add x86_64-unknown-linux-musl
cargo build --release --locked --target x86_64-unknown-linux-musl
file target/x86_64-unknown-linux-musl/release/argus      # expect: statically linked
ldd  target/x86_64-unknown-linux-musl/release/argus      # expect: "not a dynamic executable"
./target/x86_64-unknown-linux-musl/release/argus --version
```

Build a local package the same way CI does:

```bash
mkdir -p dist
strip target/x86_64-unknown-linux-musl/release/argus
tar -czf dist/argus-v0.3.0-x86_64-unknown-linux-musl.tar.gz \
    -C target/x86_64-unknown-linux-musl/release argus
( cd dist && sha256sum argus-v0.3.0-x86_64-unknown-linux-musl.tar.gz \
    > argus-v0.3.0-x86_64-unknown-linux-musl.tar.gz.sha256 )
```

`/dist` is git-ignored on purpose — these files are only for local checks.

### 4. Smoke test the installed binary (no sudo)

```bash
sh install.sh --version v0.3.0 --prefix "$HOME/.local-test" --dry-run
```

### 5. Tag and push — requires explicit approval

```bash
git tag -a v0.3.0 -m "argus 0.3.0"
git push origin main
git push origin v0.3.0
```

Pushing the tag is what triggers `.github/workflows/release.yml`. Nothing is
published before this point.

### 6. Let CI do the rest

The workflow:

1. `guard` — checks the tag matches `Cargo.toml`.
2. `build` — builds `x86_64-unknown-linux-musl` with `--locked`, strips the
   binary, packs `argus-<tag>-<target>.tar.gz` plus a `.sha256` file.
3. `release` — publishes a GitHub Release with those files attached and
   auto-generated release notes.

Watch it with:

```bash
gh run watch            # if the GitHub CLI is installed
```

### 7. Post-release verification

```bash
curl -fsSL https://api.github.com/repos/Sert1koin/ArgusScan/releases/latest \
  | grep -E '"tag_name"|browser_download_url'

# clean-room install, no sudo
sh install.sh --version v0.3.0 --prefix "$HOME/.local-test"
"$HOME/.local-test/bin/argus" --version
sh uninstall.sh --prefix "$HOME/.local-test"
```

Confirm the installer's automatic "latest" resolution works too:

```bash
sh install.sh --prefix "$HOME/.local-test"
```

---

## Rollback / yanking a bad release

```bash
# remove the release and its tag
gh release delete v0.3.0 --yes
git push --delete origin v0.3.0
git tag -d v0.3.0
```

Requires approval. Never rewrite `main`'s history to undo a release; ship a new
patch version instead.

---

## Notes

- No apt packages are needed in CI: Rust's `x86_64-unknown-linux-musl` target is
  self-contained and links statically without a separate musl toolchain.
- Adding `aarch64-unknown-linux-musl` later means adding one matrix entry and
  installing a cross linker (`gcc-aarch64-linux-gnu`) or using `cross`.
- `Cargo.lock` is committed, so `--locked` keeps builds byte-reproducible.