# ArgusScan

**ArgusScan** is a fast, asynchronous TCP port scanner for Linux, written in Rust.
The installed command is **`argus`**.

Use it to check which TCP ports are open on hosts **you own or are authorised to test**.

> **Status:** the install scripts and release automation are in place, but **no
> release has been published yet**. Until the first tagged release exists, the
> installer will report that it cannot resolve a release — build from source
> (see [Build from source](#build-from-source)) in the meantime.

---

## Install

### One-liner

```bash
curl -fsSL https://raw.githubusercontent.com/Sert1koin/ArgusScan/main/install.sh | sh
```

This fetches the prebuilt x86_64 binary from the latest GitHub Release, verifies
its SHA-256 checksum, and installs it to `/usr/local/bin/argus`.

The installer **never** calls `sudo` on its own. If `/usr/local/bin` is not
writable, it stops and tells you what to do.

The installer refuses to overwrite a file that is not an existing `argus`
installation, so it cannot clobber an unrelated program that happens to share
the name.

### No root access

```bash
curl -fsSL https://raw.githubusercontent.com/Sert1koin/ArgusScan/main/install.sh | sh -s -- --prefix "$HOME/.local"
```

Then make sure `~/.local/bin` is in your `PATH`:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
```

### Manual install

```bash
curl -fsSLO https://raw.githubusercontent.com/Sert1koin/ArgusScan/main/install.sh
sh install.sh --help          # see all options
sh install.sh --dry-run       # show what would happen
sudo sh install.sh            # install system-wide (you run sudo, not the script)
```

### Pin a specific version

```bash
sh install.sh --version v0.2.1
```

---

## Verify the installation

```bash
argus --version     # argus 0.2.1
argus --help
```

---

## Usage

```bash
argus <TARGET> [OPTIONS]
```

| Option | Description | Default |
|---|---|---|
| `<TARGET>` | IPv4 address(es), comma-separated (required) | — |
| `-p`, `--ports` | Ports: `22,80,443` or ranges like `1-1000` | `22,80,443` |
| `-t`, `--timeout` | Connection timeout in milliseconds | `500` |
| `-c`, `--concurrency` | Maximum simultaneous scans | `100` |
| `-h`, `--help` | Print help | — |
| `-V`, `--version` | Print version | — |

### Examples

```bash
# Default ports (22, 80, 443) on one host
argus 192.168.1.1

# Scan a range of ports
argus 192.168.1.1 -p 1-1000

# Specific ports, faster timeout, moderate concurrency
argus 192.168.1.1 -p 22,80,443,8080 -t 300 -c 50

# Several targets at once
argus 127.0.0.1,127.0.0.2 -p 22,80
```

### Output

```
PORT     STATE
   22/tcp  OPEN
   80/tcp  CLOSED

Scan complete.

Statistics:
  Scanned:   2
  Open:      1
  Closed:    1
  Filtered:  0
  Unreachable: 0
```

When several targets are scanned, each row is prefixed with its address
(`192.168.1.1:22/tcp`), sorted by numeric IPv4 address and then by port.

### Port states

| State | Meaning |
|---|---|
| `OPEN` | A TCP connection was established |
| `CLOSED` | Connection refused — the host is reachable, nothing is listening |
| `FILTERED` | No response within the timeout (counted, but not shown as a row) |
| `UNREACHABLE` | The host or route could not be reached |

---

## Update

Re-run the installer; it replaces an existing `argus` installation in place:

```bash
sh install.sh
```

To move to a specific version, add `--version vX.Y.Z`.

---

## Uninstall

```bash
curl -fsSLO https://raw.githubusercontent.com/Sert1koin/ArgusScan/main/uninstall.sh
sh uninstall.sh                    # removes /usr/local/bin/argus
sudo sh uninstall.sh               # if it was installed system-wide

# or, for a home-directory install:
sh uninstall.sh --prefix "$HOME/.local"
```

The uninstaller removes **only** the single `argus` binary. It refuses to delete
anything that is not a regular file or a symlink, it never deletes directories,
and it checks `--version` first so it will not remove an unrelated program that
happens to be called `argus`.

---

## Supported platforms

| Platform | Status |
|---|---|
| Linux `x86_64` | Supported — prebuilt static binary (`x86_64-unknown-linux-musl`) |
| Linux `aarch64` | Not supported yet — build from source |
| Other architectures / OSes | Not supported — build from source |

Release binaries are **statically linked against musl**, so they run on any
modern Linux distribution — Alpine, Arch, Debian, Ubuntu, Fedora, RHEL, openSUSE —
without depending on the host's glibc version.

---

## Build from source

Requires a Rust toolchain (edition 2024, Rust 1.85+):

```bash
git clone https://github.com/Sert1koin/ArgusScan.git
cd ArgusScan
cargo build --release
./target/release/argus --version
```

For a fully static binary:

```bash
rustup target add x86_64-unknown-linux-musl
cargo build --release --locked --target x86_64-unknown-linux-musl
file target/x86_64-unknown-linux-musl/release/argus   # "statically linked"
```

Install it yourself with `cargo install --path .`, which also produces `argus`.

---

## Known limitations

These are documented as they are — not as bugs to be surprised by:

- Validation errors (invalid target, invalid port, `--concurrency 0`) print a
  message but exit with status **0**.
- `FILTERED` ports are counted in the statistics but do not get a row in the
  port table.
- IPv6 and hostnames are not supported; only IPv4 literals are accepted.
- No ICMP or SYN ("stealth") scanning — only full TCP connects.
- Do not use this against hosts you do not own or have permission to test.

---

## Development

```bash
cargo fmt --check
cargo check --locked
cargo test --locked
cargo build --release --locked
```

See [RELEASING.md](RELEASING.md) for the release process.

---

## License

MIT — see [LICENSE](LICENSE).