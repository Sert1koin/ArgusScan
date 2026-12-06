#!/bin/sh
# ArgusScan installer — downloads a prebuilt release binary from GitHub Releases.
# Supported platform: Linux x86_64 (static musl binary).
#
# Usage:
#   ./install.sh [--version vX.Y.Z] [--prefix DIR] [--bin-dir DIR] [--dry-run]
#
# This script never calls sudo. If the destination is not writable it stops and
# tells you what to do.

set -eu

REPO="Sert1koin/ArgusScan"
PROG_NAME="argus"
PREFIX="/usr/local"
BIN_DIR=""
VERSION="${ARGUS_VERSION:-}"
DRY_RUN=0

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

info() {
    printf '%s\n' "$*"
}

usage() {
    cat <<EOF
ArgusScan installer

Usage: $0 [OPTIONS]

Options:
  --version <vX.Y.Z>  Install a specific release tag (default: latest)
  --prefix <dir>      Install root; binary goes to <dir>/bin (default: /usr/local)
  --bin-dir <dir>     Install the binary directly into <dir> (overrides --prefix)
  --dry-run           Show what would happen without changing anything
  -h, --help          Show this help

Supported platform:
  Linux x86_64 only (static musl binary, no glibc dependency).

Environment:
  ARGUS_VERSION       Same as --version

Examples:
  $0                              # latest release to /usr/local/bin/argus
  $0 --prefix "\$HOME/.local"     # no sudo needed
  $0 --version v0.2.1             # pin a release
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --version)
            [ $# -ge 2 ] || die "--version requires a value"
            VERSION="$2"; shift 2 ;;
        --version=*)
            VERSION="${1#*=}"; shift ;;
        --prefix)
            [ $# -ge 2 ] || die "--prefix requires a value"
            PREFIX="$2"; shift 2 ;;
        --prefix=*)
            PREFIX="${1#*=}"; shift ;;
        --bin-dir)
            [ $# -ge 2 ] || die "--bin-dir requires a value"
            BIN_DIR="$2"; shift 2 ;;
        --bin-dir=*)
            BIN_DIR="${1#*=}"; shift ;;
        --dry-run)
            DRY_RUN=1; shift ;;
        -h|--help)
            usage; exit 0 ;;
        *)
            die "unknown option: $1 (try --help)" ;;
    esac
done

[ -n "$BIN_DIR" ] || BIN_DIR="$PREFIX/bin"
TARGET_PATH="$BIN_DIR/$PROG_NAME"

# ---------------------------------------------------------------- platform ---

OS="$(uname -s)"
[ "$OS" = "Linux" ] || die "unsupported OS: $OS (only Linux is supported)"

MACHINE="$(uname -m)"
case "$MACHINE" in
    x86_64|amd64)   ARCH="x86_64" ;;
    *) die "unsupported architecture: $MACHINE (currently supported: x86_64 only)" ;;
esac

RUST_TARGET="${ARCH}-unknown-linux-musl"

# ------------------------------------------------------------------ tools ---

FETCH=""
if command -v curl >/dev/null 2>&1; then
    FETCH="curl"
elif command -v wget >/dev/null 2>&1; then
    FETCH="wget"
else
    die "neither curl nor wget found (install one, e.g. apt install curl / dnf install curl / pacman -S curl)"
fi

for tool in tar sha256sum mktemp; do
    command -v "$tool" >/dev/null 2>&1 || die "required tool not found: $tool"
done

fetch() {
    # fetch <url> <output|->
    if [ "$FETCH" = "curl" ]; then
        if [ "$2" = "-" ]; then
            curl -fsSL --max-time 30 "$1"
        else
            curl -fsSL --max-time 300 -o "$2" "$1"
        fi
    else
        if [ "$2" = "-" ]; then
            wget -q -O - --timeout=30 "$1"
        else
            wget -q -O "$2" --timeout=300 "$1"
        fi
    fi
}

# ---------------------------------------------------------------- version ---

if [ -z "$VERSION" ]; then
    info "Resolving latest release..."
    LATEST="$(fetch "https://api.github.com/repos/$REPO/releases/latest" - 2>/dev/null \
        | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)" || LATEST=""
    VERSION="$LATEST"
fi

if [ -z "$VERSION" ]; then
    die "could not determine the latest release (no releases yet, or GitHub unreachable).
       Pass an explicit version, e.g.: $0 --version v0.2.1"
fi

case "$VERSION" in
    v*) : ;;
    *)  die "version must look like vX.Y.Z (got: $VERSION)" ;;
esac

# Accept only vX.Y.Z where X, Y and Z are non-empty runs of digits.
VER_BODY="${VERSION#v}"

case "$VER_BODY" in
    '' | .* | *. | *..* | *[!0-9.]*)
        die "version must look like vX.Y.Z (got: $VERSION)"
        ;;
esac

# Exactly three dot-separated components. Evaluated in a subshell so that
# "$@" of this script is left untouched.
VER_PARTS="$( IFS='.'; set -f; set -- $VER_BODY; printf '%s' "$#" )"
[ "$VER_PARTS" -eq 3 ] || die "version must look like vX.Y.Z (got: $VERSION)"

ASSET="argus-${VERSION}-${RUST_TARGET}.tar.gz"
URL="https://github.com/$REPO/releases/download/${VERSION}/${ASSET}"
URL_SUM="${URL}.sha256"

# ------------------------------------------------------------- permission ---

WRITABLE=1
PERM_ERROR=""
if [ -d "$BIN_DIR" ]; then
    if [ ! -w "$BIN_DIR" ]; then
        WRITABLE=0
        PERM_ERROR="no write permission for $BIN_DIR"
    fi
else
    PARENT="$BIN_DIR"
    while [ ! -d "$PARENT" ] && [ "$PARENT" != "/" ]; do
        PARENT="$(dirname "$PARENT")"
    done
    if [ ! -w "$PARENT" ]; then
        WRITABLE=0
        PERM_ERROR="no write permission to create $BIN_DIR (nearest existing parent: $PARENT)"
    fi
fi

permission_die() {
    die "$1
       hint: re-run with sudo, or install into your home directory:
         $0 --prefix \"\$HOME/.local\""
}

# ------------------------------------------------- existing file safeguard ---
#
# Only ever replace a file that is demonstrably our own binary. Anything else
# (a distro package, a script, a symlink, a directory) is left untouched.

if [ -L "$TARGET_PATH" ]; then
    die "$TARGET_PATH is a symbolic link; refusing to replace it
       remove it manually if you are sure it should be replaced"
fi

if [ -e "$TARGET_PATH" ]; then
    [ -f "$TARGET_PATH" ] || die "$TARGET_PATH exists but is not a regular file; refusing to replace it"
    [ -x "$TARGET_PATH" ] || die "$TARGET_PATH exists but is not executable; refusing to replace it
       remove it manually if it is a leftover from a previous installation"

    EXISTING_VERSION="$("$TARGET_PATH" --version 2>/dev/null || true)"
    case "$EXISTING_VERSION" in
        "$PROG_NAME "[0-9]*.[0-9]*.[0-9]*)
            info "Replacing existing installation: $EXISTING_VERSION"
            ;;
        *)
            die "$TARGET_PATH already exists and does not look like ArgusScan
       (--version reported: ${EXISTING_VERSION:-nothing}).
       Refusing to overwrite an unrelated executable. Inspect it and remove it
       manually, or choose another destination with --prefix."
            ;;
    esac
fi

# ------------------------------------------------------------------ summary ---

info ""
info "ArgusScan installer"
info "  version : $VERSION"
info "  platform: $OS $MACHINE -> $RUST_TARGET"
info "  target  : $TARGET_PATH"
info ""

if [ "$DRY_RUN" -eq 1 ]; then
    RESOLVED="$(command -v "$PROG_NAME" 2>/dev/null || true)"
    [ -n "$RESOLVED" ] && info "dry-run: $PROG_NAME currently resolves to $RESOLVED"
    if [ "$WRITABLE" -eq 0 ]; then
        info "dry-run: WARNING: $PERM_ERROR"
        info "dry-run:          a real run would stop here unless you use sudo or another --prefix"
    fi
    info "dry-run: would download $URL"
    info "dry-run: would verify ${ASSET}.sha256"
    info "dry-run: would install to $TARGET_PATH"
    exit 0
fi

[ "$WRITABLE" -eq 1 ] || permission_die "$PERM_ERROR"

# --------------------------------------------------------------- download ---

TMPDIR_INSTALL="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_INSTALL"' EXIT INT TERM

info "Downloading $ASSET..."
fetch "$URL" "$TMPDIR_INSTALL/$ASSET" || die "download failed: $URL
       (check that the release exists and the repository is public)"

info "Verifying checksum..."
fetch "$URL_SUM" "$TMPDIR_INSTALL/${ASSET}.sha256" \
    || die "could not download the checksum file: $URL_SUM
       Refusing to install without verifying the download."

[ -s "$TMPDIR_INSTALL/${ASSET}.sha256" ] \
    || die "the downloaded checksum file is empty: ${ASSET}.sha256"

(
    cd "$TMPDIR_INSTALL"
    sha256sum -c "${ASSET}.sha256" >/dev/null 2>&1
) || die "checksum verification failed for $ASSET
       The download may be corrupted or tampered with. Nothing was installed."

info "  checksum OK"

info "Extracting..."
(
    cd "$TMPDIR_INSTALL"
    tar -xzf "$ASSET"
) || die "failed to extract $ASSET"

[ -f "$TMPDIR_INSTALL/$PROG_NAME" ] || die "archive did not contain a '$PROG_NAME' binary"

# ---------------------------------------------------------------- install ---

mkdir -p "$BIN_DIR" 2>/dev/null || true
[ -d "$BIN_DIR" ] || die "could not create $BIN_DIR"

if command -v install >/dev/null 2>&1; then
    install -m 0755 "$TMPDIR_INSTALL/$PROG_NAME" "$TARGET_PATH" || die "failed to install to $TARGET_PATH"
else
    cp "$TMPDIR_INSTALL/$PROG_NAME" "$TARGET_PATH" || die "failed to copy to $TARGET_PATH"
    chmod 0755 "$TARGET_PATH" || die "failed to chmod $TARGET_PATH"
fi

# ----------------------------------------------------------------- verify ---

INSTALLED_VERSION="$("$TARGET_PATH" --version 2>/dev/null || true)"
case "$INSTALLED_VERSION" in
    "$PROG_NAME "*) : ;;
    *) die "installed binary did not run correctly (got: ${INSTALLED_VERSION:-no output})" ;;
esac

info ""
info "Installed: $INSTALLED_VERSION ($TARGET_PATH)"

case ":$PATH:" in
    *":$BIN_DIR:"*) : ;;
    *)
        info ""
        info "note: $BIN_DIR is not in your PATH. Add it with:"
        info "  export PATH=\"$BIN_DIR:\$PATH\""
        info "  (add that line to your ~/.bashrc or ~/.zshrc to make it permanent)"
        ;;
esac

info ""
info "Try: $PROG_NAME --help"