#!/bin/sh
# ArgusScan uninstaller — removes the installed 'argus' binary.
#
# Usage:
#   ./uninstall.sh [--prefix DIR] [--bin-dir DIR] [--dry-run]

set -eu

PROG_NAME="argus"
PREFIX="/usr/local"
BIN_DIR=""
DRY_RUN=0

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

usage() {
    cat <<EOF
ArgusScan uninstaller

Usage: $0 [OPTIONS]

Options:
  --prefix <dir>   Uninstall root; removes <dir>/bin/argus (default: /usr/local)
  --bin-dir <dir>  Remove <dir>/argus directly (overrides --prefix)
  --dry-run        Show what would happen without removing anything
  -h, --help       Show this help

Examples:
  $0
  $0 --prefix "\$HOME/.local"
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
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

if [ ! -e "$TARGET_PATH" ]; then
    printf 'Nothing to do: %s does not exist.\n' "$TARGET_PATH"
    exit 0
fi

# Safety: only remove a regular file, and refuse to remove something that does
# not look like the ArgusScan binary.
[ -f "$TARGET_PATH" ] || die "$TARGET_PATH is not a regular file; refusing to remove it"
[ -L "$TARGET_PATH" ] && die "$TARGET_PATH is a symlink; refusing to remove it"

if [ -r "$TARGET_PATH" ]; then
    SELF_VERSION="$("$TARGET_PATH" --version 2>/dev/null || true)"
    case "$SELF_VERSION" in
        "$PROG_NAME "[0-9]*.[0-9]*.[0-9]*) : ;;
        *)
            die "$TARGET_PATH does not look like the ArgusScan binary (--version said: ${SELF_VERSION:-nothing}).
       Refusing to remove it. Remove it manually if you are sure."
            ;;
    esac
fi

if [ ! -w "$BIN_DIR" ]; then
    die "no write permission for $BIN_DIR
       hint: re-run with sudo, or point at your own prefix:
         $0 --prefix \"\$HOME/.local\""
fi

if [ "$DRY_RUN" -eq 1 ]; then
    printf 'dry-run: would remove %s\n' "$TARGET_PATH"
    exit 0
fi

rm -f "$TARGET_PATH" || die "failed to remove $TARGET_PATH"

if [ -e "$TARGET_PATH" ]; then
    die "$TARGET_PATH still exists after removal"
fi

printf 'Removed %s\n' "$TARGET_PATH"