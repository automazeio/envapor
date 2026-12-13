# Release signing

Each release ships `checksums.txt` with the SHA-256 of every archive. Two signatures prove the release came from this repository's release workflow, and not only that the download is intact:

- **Build provenance attestations** (Sigstore, ECDSA P-256) for every archive and for `checksums.txt`. These are created on every release.
- **An ML-DSA-65 signature** (FIPS 204, post-quantum) over `checksums.txt`, published as `checksums.txt.mldsa65.sig`. This is created once the signing key is set up (see below).

## Verifying a release

The install scripts do this for you. They embed the public key, download `checksums.txt.mldsa65.sig` when the release has one, and check it if an `openssl` 3.5 or newer is on your PATH. Without one they fall back to the SHA-256 checksum and say so. Set `ENVAPOR_REQUIRE_SIGNATURE=1` to make them refuse to install unless the signature is present and valid.

To check by hand, download the archive, `checksums.txt` and, if present, `checksums.txt.mldsa65.sig` from the release page.

Check the build provenance with the GitHub CLI:

```bash
gh attestation verify envapor_0.2.0_linux_amd64.tar.gz --repo automazeio/envapor
```

Check the ML-DSA-65 signature with OpenSSL 3.5 or newer, using the public key from this repository (`keys/release-mldsa65.pub.pem`):

```bash
openssl pkeyutl -verify -pubin -inkey release-mldsa65.pub.pem -rawin -in checksums.txt -sigfile checksums.txt.mldsa65.sig
```

Without OpenSSL 3.5, use the script in this repository (it needs Python 3.9+ and the pinned `cryptography` package):

```bash
pip install --require-hashes -r .github/scripts/requirements-release-sign.txt
```

```bash
python3 .github/scripts/release_sign.py verify keys/release-mldsa65.pub.pem checksums.txt checksums.txt.mldsa65.sig
```

Then check the archive against `checksums.txt`:

```bash
sha256sum --ignore-missing -c checksums.txt
```

Take the public key from the repository, never from the release itself: someone who can replace release files could replace a key shipped next to them.

## Setting up the ML-DSA key (maintainers, once)

1. On a trusted machine, create the key pair. With OpenSSL 3.5+:

   ```bash
   openssl genpkey -algorithm ML-DSA-65 -out release-mldsa65.key
   ```

   ```bash
   openssl pkey -in release-mldsa65.key -pubout -out release-mldsa65.pub.pem
   ```

   Or with the script: `python3 .github/scripts/release_sign.py keygen release-mldsa65.key release-mldsa65.pub.pem`.

2. Add the contents of `release-mldsa65.key` as the repository secret `RELEASE_MLDSA_KEY` (Settings → Secrets and variables → Actions).
3. Commit `release-mldsa65.pub.pem` as `keys/release-mldsa65.pub.pem`, and paste the same key into `installers/install.sh` and `installers/install.ps1`. The release workflow checks each new signature against the committed key before uploading, and CI fails if the installers' copies differ.
4. Store the private key offline (for example in a password manager) and delete the local copy.

Until the secret exists, the release workflow skips the ML-DSA step with a notice and still publishes the attestations.

To rotate the key, repeat these steps and keep the old public key in the repository history, so older releases stay verifiable.

The current key's SHA-256 fingerprint (of the PEM file) is `357083acc8a2fbf65c2d85d246dec90676e48da0b4b623c931af29d1ef70b08d`. Check it with `sha256sum keys/release-mldsa65.pub.pem`.
