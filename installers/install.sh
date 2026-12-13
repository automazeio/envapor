#!/bin/sh
# Envapor installer for Linux (and macOS as a fallback to Homebrew).
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/automazeio/envapor/main/installers/install.sh | sh
#
# Environment overrides:
#   ENVAPOR_VERSION      Release tag to install (e.g. v1.2.3). Defaults to latest.
#   ENVAPOR_INSTALL_DIR  Target directory. Defaults to /usr/local/bin when
#                        writable, otherwise ~/.local/bin.
#   ENVAPOR_REPO         GitHub owner/repo to download from. Defaults to
#                        automazeio/envapor (override for testing forks).
#   ENVAPOR_REQUIRE_SIGNATURE
#                        Set to 1 to refuse installing unless the release's
#                        ML-DSA-65 signature is present and verified (needs
#                        OpenSSL 3.5 or newer).
set -eu

REPO="${ENVAPOR_REPO:-automazeio/envapor}"
BINARY="envapor"

info() { printf 'envapor: %s\n' "$1"; }
err() { printf 'envapor: error: %s\n' "$1" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || err "required command not found: $1"; }

need curl
need tar

DEFAULT_REPO="automazeio/envapor"
REQUIRE_SIGNATURE="${ENVAPOR_REQUIRE_SIGNATURE:-0}"

# ML-DSA-65 public key that signs checksums.txt (keys/release-mldsa65.pub.pem).
# It is embedded here, not downloaded, so it cannot be swapped together with
# the release files. Keep the two in sync (CI checks this).
release_pubkey() {
  cat <<'PUBKEY'
-----BEGIN PUBLIC KEY-----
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
fHXFNQHt
-----END PUBLIC KEY-----
PUBKEY
}

# verify_signature checks checksums.txt against the release's ML-DSA-65
# signature when one exists and the local OpenSSL supports ML-DSA (3.5+).
# Without either it falls back to the checksum alone, unless
# ENVAPOR_REQUIRE_SIGNATURE=1.
verify_signature() {
  skip() {
    [ "$REQUIRE_SIGNATURE" = "1" ] && err "$1 (ENVAPOR_REQUIRE_SIGNATURE=1)"
    info "$1; relying on the SHA-256 checksum"
  }
  if [ "$REPO" != "$DEFAULT_REPO" ]; then
    skip "not checking the signature of a fork (${REPO})"
    return 0
  fi
  if ! curl -fsSL "${base}/checksums.txt.mldsa65.sig" -o "${tmp}/checksums.txt.mldsa65.sig" 2>/dev/null; then
    skip "release ${version} has no ML-DSA signature"
    return 0
  fi
  if ! command -v openssl >/dev/null 2>&1 ||
    ! openssl list -signature-algorithms 2>/dev/null | grep -q 'ML-DSA-65'; then
    skip "openssl 3.5+ not found, cannot check the ML-DSA signature"
    return 0
  fi
  release_pubkey > "${tmp}/release-mldsa65.pub.pem"
  if openssl pkeyutl -verify -pubin -inkey "${tmp}/release-mldsa65.pub.pem" -rawin \
    -in "${tmp}/checksums.txt" -sigfile "${tmp}/checksums.txt.mldsa65.sig" >/dev/null 2>&1; then
    info "verified ML-DSA-65 signature of checksums.txt"
  else
    err "ML-DSA signature check FAILED for checksums.txt; not installing"
  fi
}

os="$(uname -s)"
case "$os" in
  Linux) os="linux" ;;
  Darwin) os="darwin" ;;
  *) err "unsupported operating system: $os (download a release from https://github.com/${REPO}/releases)" ;;
esac

arch="$(uname -m)"
case "$arch" in
  x86_64 | amd64) arch="amd64" ;;
  aarch64 | arm64) arch="arm64" ;;
  *) err "unsupported architecture: $arch" ;;
esac

version="${ENVAPOR_VERSION:-}"
if [ -z "$version" ]; then
  info "resolving latest release"
  # Resolve the latest tag via the releases/latest redirect rather than the
  # GitHub API, which rate-limits unauthenticated requests (shared CI egress
  # IPs hit the limit constantly).
  effective="$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
    "https://github.com/${REPO}/releases/latest")" || err "could not reach GitHub to resolve latest release"
  version="${effective##*/tag/}"
fi
case "$version" in
  "" | */*) err "could not determine release version" ;;
esac
number="${version#v}"

asset="${BINARY}_${number}_${os}_${arch}.tar.gz"
base="https://github.com/${REPO}/releases/download/${version}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

info "downloading ${asset}"
curl -fsSL "${base}/${asset}" -o "${tmp}/${asset}" || err "failed to download ${asset}"
curl -fsSL "${base}/checksums.txt" -o "${tmp}/checksums.txt" || err "failed to download checksums.txt"

verify_signature

info "verifying checksum"
expected="$(awk -v f="$asset" '$2 == f { print $1 }' "${tmp}/checksums.txt" | head -n1)"
[ -n "$expected" ] || err "checksum for ${asset} not found in checksums.txt"
if command -v sha256sum >/dev/null 2>&1; then
  actual="$(sha256sum "${tmp}/${asset}" | awk '{print $1}')"
elif command -v shasum >/dev/null 2>&1; then
  actual="$(shasum -a 256 "${tmp}/${asset}" | awk '{print $1}')"
else
  err "no SHA-256 tool found (need sha256sum or shasum)"
fi
[ "$expected" = "$actual" ] || err "checksum mismatch for ${asset}"

tar -xzf "${tmp}/${asset}" -C "${tmp}"
[ -f "${tmp}/${BINARY}" ] || err "binary '${BINARY}' not found in archive"

dir="${ENVAPOR_INSTALL_DIR:-}"
if [ -z "$dir" ]; then
  if [ -d "/usr/local/bin" ] && [ -w "/usr/local/bin" ]; then
    dir="/usr/local/bin"
  else
    dir="${HOME}/.local/bin"
  fi
fi
mkdir -p "$dir"

if ! install -m 0755 "${tmp}/${BINARY}" "${dir}/${BINARY}" 2>/dev/null; then
  cp "${tmp}/${BINARY}" "${dir}/${BINARY}"
  chmod 0755 "${dir}/${BINARY}"
fi

# Install the git-envapor shim so `git envapor <command>` works. A relative
# symlink keeps it valid if the directory is later moved.
if ln -sf "${BINARY}" "${dir}/git-${BINARY}" 2>/dev/null; then
  info "enabled 'git envapor'"
fi

info "installed ${BINARY} ${version} to ${dir}/${BINARY}"

case ":${PATH}:" in
  *":${dir}:"*) ;;
  *) info "add ${dir} to your PATH, e.g. export PATH=\"${dir}:\$PATH\"" ;;
esac
