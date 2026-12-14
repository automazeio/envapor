# Changelog

All notable changes to Envapor are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- The README, user guide and agent skill pointed CI users to `automazeio/setup-envapor@v1`, which does not exist. They now use the action bundled in this repo: `automazeio/envapor/.github/actions/setup-envapor@v0.3.1`.

## [0.3.1] - 2026-12-13

### Fixed

- The release signing step now reads ML-DSA-65 keys made with `openssl genpkey`, which store the seed and the expanded key together. In v0.3.0 this step failed, so v0.3.0 has no ML-DSA signature. Its binaries, checksums and provenance attestations are fine.

## [0.3.0] - 2026-12-13

### Added

- `envapor doctor` and `envapor verify` warn about env-like files Envapor does not encrypt, such as `prod.env`, `.env-staging`, `.env_local` and `.envrc`. This is a warning only and does not change the exit code.
- Releases include build provenance attestations and an ML-DSA-65 (post-quantum) signature over `checksums.txt`. See `docs/release-signing.md`.
- CI runs `envapor verify` on every push and pull request.
- The install scripts check the release's ML-DSA-65 signature when `openssl` 3.5+ is available, and fall back to the SHA-256 checksum otherwise. `ENVAPOR_REQUIRE_SIGNATURE=1` makes the signature mandatory.
- `envapor verify` warns about legacy `v1` tokens, which are not bound to their variable name, and says how to upgrade them.

### Removed

- The unused `HOMEBREW_TAP_TOKEN` is no longer passed to the release job.

## [0.2.0] - 2026-12-13

### Changed

- The pre-commit guard and `envapor verify` now report "unsafe .env content" and give a reason for each problem. They mention plaintext and the clean filter only when a value really is plaintext.
- Checkout and `envapor decrypt` warn about `ENC[...]` values marked `PUBLIC`, and `envapor migrate` refuses to run while a file contains one.

### Fixed

- `PUBLIC` markers now apply to plaintext values only. An `ENC[...]` value with a `PUBLIC` marker stays encrypted and is reported by the pre-commit guard and `envapor verify`.
- `.env` files in directories with non-ASCII names are now listed correctly by the pre-commit guard, `verify` and other commands.
- Text after a closing quote that is not a comment (for example `KEY="abc"def` or `KEY="abc"#def`) is now treated as part of the value.
- A Windows-only test failure in the non-ASCII path test.

## [0.1.0] - 2026-07-15

### Added

- Initial release. Transparent encryption of `.env` values in Git via clean/smudge
  filters, a pre-commit guard, AES-256-GCM with HKDF-derived subkeys, and
  deterministic, context-bound `ENC[v2:...]` tokens for readable diffs and clean
  merges. Includes `keygen`, `keys`, `init`, `status`, `doctor`, `verify`,
  `encrypt`, `decrypt`, `migrate`, and `install-git-shim` commands, a `git envapor` Git
  subcommand shim, a first-party GitHub Action, install scripts for
  macOS/Linux/Windows, and an agent skill.
- `envapor verify` command that checks the Git-stored (index) content of managed
  `.env` files and exits non-zero if any non-`PUBLIC` value is still plaintext,
  for use in CI and pre-push hooks.

[Unreleased]: https://github.com/automazeio/envapor/compare/v0.3.1...HEAD
[0.3.1]: https://github.com/automazeio/envapor/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/automazeio/envapor/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/automazeio/envapor/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/automazeio/envapor/releases/tag/v0.1.0
