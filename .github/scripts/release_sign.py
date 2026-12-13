#!/usr/bin/env python3
"""Sign and verify Envapor release checksums with ML-DSA-65 (FIPS 204).

The release workflow signs checksums.txt so users can check that the
binaries came from the project, not only that they downloaded intact.
The signature is pure ML-DSA-65 with an empty context, the same scheme
OpenSSL 3.5+ uses, so either tool can verify it:

    openssl pkeyutl -verify -pubin -inkey release-mldsa65.pub.pem \\
        -rawin -in checksums.txt -sigfile checksums.txt.mldsa65.sig

Commands:

    keygen PRIVATE_OUT PUBLIC_OUT   create a key pair (run on a trusted machine)
    sign IN SIG_OUT                 sign IN with the key in $RELEASE_MLDSA_KEY
    verify PUBLIC IN SIG            check a signature, exit 1 if it is invalid

The private key is read only from the RELEASE_MLDSA_KEY environment
variable (PEM, PKCS#8), so it never has to touch the disk in CI. Both the
seed-only layout this script writes and the "seed + expanded key" layout
that `openssl genpkey` writes by default are accepted.
"""

import base64
import os
import sys

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import mldsa


def keygen(private_out: str, public_out: str) -> None:
    key = mldsa.MLDSA65PrivateKey.generate()
    private_pem = key.private_bytes(
        serialization.Encoding.PEM,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )
    fd = os.open(private_out, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "wb") as f:
        f.write(private_pem)
    with open(public_out, "wb") as f:
        f.write(
            key.public_key().public_bytes(
                serialization.Encoding.PEM,
                serialization.PublicFormat.SubjectPublicKeyInfo,
            )
        )
    print(f"wrote {private_out} (secret, mode 600) and {public_out}")


# DER encoding of the ML-DSA-65 OID, 2.16.840.1.101.3.4.3.18 (FIPS 204).
_MLDSA65_OID = bytes.fromhex("0609608648016503040312")


def _der_read(buf: bytes, pos: int) -> tuple[int, bytes, int]:
    """Read one DER element at pos; return (tag, content, next position)."""
    if pos + 2 > len(buf):
        raise ValueError("truncated DER")
    tag, length = buf[pos], buf[pos + 1]
    pos += 2
    if length & 0x80:
        n = length & 0x7F
        if n == 0 or n > 3 or pos + n > len(buf):
            raise ValueError("bad DER length")
        length = int.from_bytes(buf[pos : pos + n], "big")
        pos += n
    if pos + length > len(buf):
        raise ValueError("truncated DER")
    return tag, buf[pos : pos + length], pos + length


def _seed_from_openssl_pkcs8(pem: bytes) -> bytes:
    """Return the 32-byte seed from an OpenSSL 3.5 "seed + expanded key"
    ML-DSA-65 PKCS#8 key. The cryptography package reads only the
    seed-only layout, so this is the one layout it cannot load itself."""
    lines = pem.decode("ascii").strip().splitlines()
    if lines[0] != "-----BEGIN PRIVATE KEY-----" or lines[-1] != "-----END PRIVATE KEY-----":
        raise ValueError("not an unencrypted PKCS#8 PEM key")
    der = base64.b64decode("".join(lines[1:-1]), validate=True)
    tag, body, end = _der_read(der, 0)
    if tag != 0x30 or end != len(der):
        raise ValueError("not a PKCS#8 key")
    tag, _, pos = _der_read(body, 0)  # version
    if tag != 0x02:
        raise ValueError("not a PKCS#8 key")
    tag, alg, pos = _der_read(body, pos)
    if tag != 0x30 or alg != _MLDSA65_OID:
        raise ValueError("not an ML-DSA-65 key")
    tag, private, _ = _der_read(body, pos)
    if tag != 0x04:
        raise ValueError("not a PKCS#8 key")
    tag, both, end = _der_read(private, 0)
    if tag != 0x30 or end != len(private):
        raise ValueError(
            "the key has no seed (expanded-key-only layout); regenerate it with "
            "'openssl genpkey' or this script's keygen"
        )
    tag, seed, pos = _der_read(both, 0)
    if tag != 0x04 or len(seed) != 32:
        raise ValueError("unexpected ML-DSA-65 seed")
    return seed


def _load_private_key(pem: bytes) -> object:
    try:
        return serialization.load_pem_private_key(pem, password=None)
    except ValueError:
        try:
            seed = _seed_from_openssl_pkcs8(pem)
        except (ValueError, UnicodeDecodeError) as e:
            sys.exit(f"release_sign: cannot read RELEASE_MLDSA_KEY: {e}")
        return mldsa.MLDSA65PrivateKey.from_seed_bytes(seed)


def sign(in_path: str, sig_out: str) -> None:
    pem = os.environ.get("RELEASE_MLDSA_KEY", "").encode()
    if not pem.strip():
        sys.exit("release_sign: RELEASE_MLDSA_KEY is empty")
    key = _load_private_key(pem)
    if not isinstance(key, mldsa.MLDSA65PrivateKey):
        sys.exit("release_sign: RELEASE_MLDSA_KEY is not an ML-DSA-65 key")
    with open(in_path, "rb") as f:
        data = f.read()
    signature = key.sign(data)
    # Check the result against the public half before publishing it.
    key.public_key().verify(signature, data)
    with open(sig_out, "wb") as f:
        f.write(signature)
    print(f"signed {in_path} -> {sig_out} ({len(signature)} bytes)")


def verify(public_path: str, in_path: str, sig_path: str) -> None:
    with open(public_path, "rb") as f:
        key = serialization.load_pem_public_key(f.read())
    if not isinstance(key, mldsa.MLDSA65PublicKey):
        sys.exit("release_sign: public key is not an ML-DSA-65 key")
    with open(in_path, "rb") as f:
        data = f.read()
    with open(sig_path, "rb") as f:
        signature = f.read()
    try:
        key.verify(signature, data)
    except InvalidSignature:
        sys.exit(f"release_sign: INVALID signature for {in_path}")
    print(f"valid ML-DSA-65 signature for {in_path}")


def main(argv: list[str]) -> None:
    commands = {"keygen": (keygen, 2), "sign": (sign, 2), "verify": (verify, 3)}
    if len(argv) < 2 or argv[1] not in commands:
        sys.exit(__doc__)
    fn, nargs = commands[argv[1]]
    if len(argv) != nargs + 2:
        sys.exit(__doc__)
    fn(*argv[2:])


if __name__ == "__main__":
    main(sys.argv)
