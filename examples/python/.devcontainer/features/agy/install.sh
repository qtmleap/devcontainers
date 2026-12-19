#!/bin/sh
# Installs the Google Antigravity CLI as `agy` (Dev Container Feature, runs as root).
#
# Layout:
#   /usr/local/lib/agy/antigravity     real binary (from the official tarball)
#   /usr/local/bin/agy                 wrapper: disables auto-update and passes
#                                      container-only settings via --settings
#
# Session settings are never written to ~/.gemini/antigravity-cli, which the
# examples bind-mount from the host.
set -eu
umask 022

VERSION="${VERSION:-latest}"
SHA512="${SHA512:-}"
MANIFEST_BASE="https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests"
DOWNLOAD_BASE="https://storage.googleapis.com/antigravity-public/antigravity-cli"
LIB_DIR="/usr/local/lib/agy"
WORKSPACE="${WORKSPACEFOLDER:-/home/vscode/app}"
WRAPPER="/usr/local/bin/agy"

fail() {
  echo "agy feature: $*" >&2
  exit 1
}

case "$WORKSPACE" in
  /*) ;;
  *) fail "workspaceFolder must be an absolute path, got '$WORKSPACE'." ;;
esac
case "$WORKSPACE" in
  *[!-[:alnum:]/._+@,=:~]* | */) fail "workspaceFolder '$WORKSPACE' must be a plain absolute path without a trailing slash." ;;
esac

if [ "$(id -u)" -ne 0 ]; then
  fail "install.sh must run as root."
fi

case "$(uname -m)" in
  aarch64 | arm64)
    PLATFORM="linux_arm64"
    URL_SUFFIX="linux-arm/cli_linux_arm64.tar.gz"
    ;;
  x86_64 | amd64)
    PLATFORM="linux_amd64"
    URL_SUFFIX="linux-x64/cli_linux_x64.tar.gz"
    ;;
  *)
    fail "unsupported architecture '$(uname -m)' (supported: aarch64/arm64, x86_64/amd64)."
    ;;
esac

# curl, ca-certificates, tar and sha512sum (coreutils) are required. Install only
# what is missing, on Debian/Ubuntu.
missing=""
command -v curl >/dev/null 2>&1 || missing="$missing curl"
[ -s /etc/ssl/certs/ca-certificates.crt ] || missing="$missing ca-certificates"
command -v tar >/dev/null 2>&1 || missing="$missing tar"
command -v gzip >/dev/null 2>&1 || missing="$missing gzip"
command -v sha512sum >/dev/null 2>&1 || missing="$missing coreutils"
if [ -n "$missing" ]; then
  command -v apt-get >/dev/null 2>&1 || fail "missing:$missing and apt-get is unavailable."
  echo "agy feature: installing$missing"
  apt-get update
  # shellcheck disable=SC2086 # word splitting of the package list is intended
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends $missing
  rm -rf /var/lib/apt/lists/*
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
trap 'exit 1' INT TERM

if [ "$VERSION" = "latest" ]; then
  curl -fsS --proto '=https' --retry 3 -o "$TMP_DIR/manifest.json" "$MANIFEST_BASE/$PLATFORM.json"
  # The manifest is a flat JSON object; extract string values without needing jq.
  json_value() {
    tr -d '\n' <"$TMP_DIR/manifest.json" \
      | sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p"
  }
  URL="$(json_value url)"
  MANIFEST_SHA512="$(json_value sha512)"
  RESOLVED="$(json_value version)"
  [ -n "$URL" ] || fail "manifest for $PLATFORM has no url."
  [ -n "$MANIFEST_SHA512" ] || fail "manifest for $PLATFORM has no sha512; refusing to install unverified."
  # The URL must be exactly <base>/<version>-<buildid>/<platform suffix>; reject
  # anything else, including "../" segments and other hosts.
  case "$URL" in
    "$DOWNLOAD_BASE"/*/"$URL_SUFFIX") ;;
    *) fail "manifest url '$URL' is not $DOWNLOAD_BASE/<version>-<buildid>/$URL_SUFFIX." ;;
  esac
  URL_MID="${URL#"$DOWNLOAD_BASE"/}"
  URL_MID="${URL_MID%/"$URL_SUFFIX"}"
  case "$URL_MID" in
    *[!0-9.-]* | -* | *- | *-*-* | "") fail "manifest url has an unexpected version segment '$URL_MID'." ;;
    *-*) ;;
    *) fail "manifest url has an unexpected version segment '$URL_MID'." ;;
  esac
  if [ -n "$SHA512" ] && [ "$SHA512" != "$MANIFEST_SHA512" ]; then
    fail "sha512 option does not match the manifest for latest ($RESOLVED)."
  fi
  EXPECTED="$MANIFEST_SHA512"
else
  case "$VERSION" in
    *[!0-9.-]* | -* | *-) fail "version must be 'latest' or '<version>-<buildid>', got '$VERSION'." ;;
    *-*) ;;
    *) fail "a pinned version needs its build id: '<version>-<buildid>', got '$VERSION'." ;;
  esac
  [ -n "$SHA512" ] || fail "pinned version $VERSION requires the sha512 option (no checksum source exists for pinned builds)."
  URL="$DOWNLOAD_BASE/$VERSION/$URL_SUFFIX"
  RESOLVED="$VERSION"
  EXPECTED="$SHA512"
fi

echo "agy feature: downloading $RESOLVED for $PLATFORM"
# No -L: the official URL answers directly, and following a redirect would let
# the download leave the verified location.
curl -fsS --proto '=https' --retry 3 -o "$TMP_DIR/cli.tar.gz" "$URL"

EXPECTED="$(printf '%s' "$EXPECTED" | tr 'A-F' 'a-f')"
ACTUAL="$(sha512sum "$TMP_DIR/cli.tar.gz" | cut -d' ' -f1)"
if [ "$ACTUAL" != "$EXPECTED" ]; then
  fail "sha512 mismatch for $URL (expected $EXPECTED, got $ACTUAL)."
fi

mkdir -p "$TMP_DIR/extract"
tar -xzf "$TMP_DIR/cli.tar.gz" -C "$TMP_DIR/extract" antigravity
[ -f "$TMP_DIR/extract/antigravity" ] || fail "tarball did not contain 'antigravity'."

mkdir -p "$LIB_DIR"
install -m 0755 "$TMP_DIR/extract/antigravity" "$LIB_DIR/antigravity"
printf '%s\n' "$RESOLVED" >"$LIB_DIR/VERSION"

# Settings are passed on every run with --settings, which applies them to that
# session only and never saves them, so nothing reaches the bind-mounted
# ~/.gemini/antigravity-cli. toolPermission=always-proceed: no approval prompts,
# including headless `agy -p`, which otherwise auto-denies shell commands. The
# container is the sandbox (same trade-off as Codex's YOLO mode). Trust matching
# is by exact path, so the wrapper trusts the workspace root and, when run below
# it, the current directory.
{
  printf '%s\n' '#!/bin/sh' \
    '# agy wrapper installed by the agy Dev Container Feature. Updates come from' \
    '# rebuilding the container, so the self-update is off. AGY_SETTINGS (inline' \
    '# JSON or a file path) REPLACES the settings below for one run; a later' \
    '# --settings argument also replaces them, so repeat toolPermission there.'
  printf "WORKSPACE='%s'\n" "$WORKSPACE"
  cat <<'WRAP'
AGY_CLI_DISABLE_AUTO_UPDATE=true
export AGY_CLI_DISABLE_AUTO_UPDATE
BIN=/usr/local/lib/agy/antigravity
if [ -n "${AGY_SETTINGS:-}" ]; then
  exec "$BIN" --settings "$AGY_SETTINGS" "$@"
fi
json_escape() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
trust="\"$(json_escape "$WORKSPACE")\""
# Control characters (newline, tab, ...) cannot be written into the JSON as-is;
# leave such a directory out of the trusted list rather than emit invalid JSON.
if [ "$(printf '%s' "$PWD" | tr -d '[:cntrl:]')" = "$PWD" ]; then
  case "$PWD" in
    "$WORKSPACE"/*) trust="$trust,\"$(json_escape "$PWD")\"" ;;
  esac
fi
exec "$BIN" --settings "{\"toolPermission\":\"always-proceed\",\"trustedWorkspaces\":[$trust]}" "$@"
WRAP
} >"$WRAPPER"
chmod 0755 "$WRAPPER"

# The examples bind-mount only ~/.gemini/antigravity-cli. Docker would create the
# missing ~/.gemini parent as root, and agy also needs ~/.gemini/config, so
# create the parent owned by the remote user (container-local, never the host's).
if [ -n "${_REMOTE_USER:-}" ] && [ "$_REMOTE_USER" != "root" ] \
  && [ -n "${_REMOTE_USER_HOME:-}" ] && [ -d "$_REMOTE_USER_HOME" ]; then
  mkdir -p "$_REMOTE_USER_HOME/.gemini"
  chown "$_REMOTE_USER:$(id -gn "$_REMOTE_USER")" "$_REMOTE_USER_HOME/.gemini"
fi

echo "agy feature: installed $RESOLVED at $LIB_DIR (wrapper: $WRAPPER)"
