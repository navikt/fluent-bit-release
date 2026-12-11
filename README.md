# fluent-bit-release

Statically compiled fluent-bit binaries for Linux x86_64.

## Overview

This repository automatically builds and releases statically compiled versions of [Fluent Bit](https://github.com/fluent/fluent-bit) for Linux x86_64 in two variants:

- **Standard build**: Fully static, no Lua support (smaller, maximum portability)
- **LuaJIT build**: Fully static with embedded LuaJIT (supports Lua filter plugin)

Builds are triggered daily to check for new Fluent Bit releases and can also be manually triggered.

## Features

- **Static Linking**: Binaries do not require shared libraries at startup
- **Multiple Variants**: Choose between standard or LuaJIT-enabled builds
- **Automated Builds**: Daily checks for new Fluent Bit releases
- **Platform**: Linux x86_64, with release smoke tests on Red Hat UBI 8, 9, and 10
- **Source**: Official Fluent Bit releases from https://github.com/fluent/fluent-bit

## Installation

Download the latest release from the [Releases](https://github.com/navikt/fluent-bit-release/releases) page:

### Standard Build (Recommended for most users)

```bash
# Replace VERSION with the desired version
VERSION=5.2.1
wget https://github.com/navikt/fluent-bit-release/releases/download/v${VERSION}/fluent-bit-${VERSION}-linux-x86_64-static.tar.gz
tar -xzf fluent-bit-${VERSION}-linux-x86_64-static.tar.gz
cd fluent-bit-linux-x86_64
./fluent-bit --version
```

**Use this if:** You don't need Lua filter support and want the smallest binary.

### LuaJIT Build (For Lua filter support)

```bash
# Replace VERSION with the desired version
VERSION=5.2.1
wget https://github.com/navikt/fluent-bit-release/releases/download/v${VERSION}/fluent-bit-${VERSION}-linux-x86_64-static-luajit.tar.gz
tar -xzf fluent-bit-${VERSION}-linux-x86_64-static-luajit.tar.gz
cd fluent-bit-linux-x86_64
./fluent-bit --version
```

**Use this if:** You need the Lua filter plugin for custom data processing.

### Verify Download Integrity

Each variant includes SHA256 and SHA512 checksums for verification:

**Standard build:**

```bash
# Download checksums
wget https://github.com/navikt/fluent-bit-release/releases/download/v${VERSION}/fluent-bit-${VERSION}-linux-x86_64-static.tar.gz.sha256
wget https://github.com/navikt/fluent-bit-release/releases/download/v${VERSION}/fluent-bit-${VERSION}-linux-x86_64-static.tar.gz.sha512

# Verify SHA256
sha256sum -c fluent-bit-${VERSION}-linux-x86_64-static.tar.gz.sha256

# Or verify SHA512
sha512sum -c fluent-bit-${VERSION}-linux-x86_64-static.tar.gz.sha512
```

**LuaJIT build:**

```bash
# Download checksums
wget https://github.com/navikt/fluent-bit-release/releases/download/v${VERSION}/fluent-bit-${VERSION}-linux-x86_64-static-luajit.tar.gz.sha256
wget https://github.com/navikt/fluent-bit-release/releases/download/v${VERSION}/fluent-bit-${VERSION}-linux-x86_64-static-luajit.tar.gz.sha512

# Verify SHA256
sha256sum -c fluent-bit-${VERSION}-linux-x86_64-static-luajit.tar.gz.sha256

# Or verify SHA512
sha512sum -c fluent-bit-${VERSION}-linux-x86_64-static-luajit.tar.gz.sha512
```

## Manual Trigger

To manually trigger a build:

1. Go to the [Actions](https://github.com/navikt/fluent-bit-release/actions) tab
2. Select "Build and Release Fluent Bit" workflow
3. Click "Run workflow"
4. **Optional**: Specify a Fluent Bit version (e.g., `5.2.1`) or leave empty for latest
5. **Optional**: Enable "Dry run mode" to test the build without creating a release

### Build Modes

- **Latest version (default)**: Leave version input empty, workflow fetches the latest Fluent Bit release
- **Specific version**: Enter a version number (e.g., `5.2.1`) to try building that upstream tag with the current dependency pins
- **Dry run**: Enable to build without creating a GitHub release (useful for testing)

**Note**: When specifying a version manually, the workflow will build it even if a release already exists (useful for rebuilding).

## Dry Run Mode

The workflow includes a dry run mode for testing:

- **Pull Requests**: Automatically builds `5.2.1` in dry run mode on PRs to `main`
- **Manual Trigger**: Can be enabled via the "Dry run mode" checkbox when manually triggering
- **Behavior**: Builds, packages, and smoke-tests both variants but skips release creation

This allows testing the build process before merging changes.

## Local Testing

Run the same builder that GitHub Actions uses with Docker on x86_64:

```bash
docker build -f Dockerfile.test -t fluent-bit-test .
mkdir -p artifacts
docker run --rm -v "$PWD/artifacts:/output" fluent-bit-test no-lua 5.2.1
docker run --rm -v "$PWD/artifacts:/output" fluent-bit-test luajit 5.2.1
```

The build checks the ELF for a dynamic loader or shared-library dependencies and reads the linker map to confirm the intended archives were used. The tarballs and their SHA256 and SHA512 checksums are written to `artifacts/`. To run the release smoke tests locally:

```bash
for rhel in 8 9 10; do
  docker run --rm -v "$PWD/artifacts:/artifacts:ro" \
    -v "$PWD/smoke-test.sh:/smoke-test.sh:ro" \
    "registry.access.redhat.com/ubi${rhel}/ubi:latest" \
    bash /smoke-test.sh 5.2.1 || exit 1
done
```

Each smoke test verifies the packaged checksums and runs a dummy-input-to-stdout pipeline, including a Lua filter for the LuaJIT variant. UBI tests run in containers on the CI host kernel; they do not test every RHEL kernel or plugin configuration.

## Build Configuration

`build-static-libs.sh` pins and verifies the source archives for the separately built static dependencies:

| Library | Version | Variant |
| --- | --- | --- |
| OpenSSL | 4.1.1 | Both |
| zlib | 1.4 | Both |
| zstd | 1.6.0 | Both |
| LuaJIT | 2.1 rolling commit `b82d612fe6d4` | LuaJIT only |

Other embedded libraries (such as SQLite, nghttp2, and librdkafka) come from the official Fluent Bit 5.2.1 source and are not independently upgraded. Both builds disable systemd input, YAML config, WASM, and Kafka dynamic plugin loading. The embedded OpenSSL is not the Red Hat system OpenSSL and does not imply RHEL FIPS support.
