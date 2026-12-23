# Build and release

OfficeFish targets Sailfish OS 5.2.0.15 ARM64 and Qt 5.6.3. Use the local
Sailfish Docker image
`ghcr.io/sailfishos-open/docker-sailfishos-builder-aarch64:5.2.0.15`.
The scripts default to the recorded image ID. Set `OFFICEFISH_SDK_IMAGE`
to select another installed image explicitly. The build installs SDK
dependencies in a disposable container and verifies the upstream inputs
in [UPSTREAM.md](UPSTREAM.md).

## Build and install

Run the build from an extracted source ZIP or the matching Git checkout.

```sh
bash scripts/build-on-mac.sh
```

The build writes the RPM, its matching source archive, build log, dependency
audit and release scan under `out/`. It can reuse the dependency cache from
earlier OfficeFish sources under `~/Developer`.

With Developer Mode and SSH enabled, set `JOLLA_SSH_TARGET` to your phone's
SSH target in `defaultuser@host` form. Then run the install script.

```sh
bash scripts/install-on-jolla.sh "$JOLLA_SSH_TARGET"
```

The install script verifies the transferred RPM before upgrading it. See
[Device testing](docs/Device-testing.md) for the Jolla checks and log command.

## Publish a prerelease

Sign in to GitHub CLI as the repository owner. From the versioned source
checkout on the Mac, run the publisher.

```sh
bash scripts/prerelease-on-mac.sh
```

The script checks the source diff before building and checks that the packaged
source matches the staged files. It advances the default branch and sets the
version tag in one Git push. This preserves the gallery and other repository
files outside the source package. It attaches the ARM64 RPM, matching source
archive and `SHA256SUMS` to a GitHub prerelease, then verifies the release
downloads. To retry an interrupted upload of an already verified local build,
run the same command with `--reuse-build`.

## Maintenance

- For a dependency update, review the pins, hashes and licence notices in
  [UPSTREAM.md](UPSTREAM.md). The SDK audits the locked editor build
  dependencies and writes the report to `out/npm-audit.json`.
- The RPM runs MIME registry, format, encoding, licence and engine smoke
  checks. Use `OFFICEFISH_DEBUG_SMOKE=1` to collect an engine backtrace for
  a smoke test crash. A failed fidelity check can leave comparison files
  in `out/office-fidelity-<version>-<release>.tar.gz`.
- Before release, check installation and the affected features on a Sailfish
  device using the [device checklist](docs/Device-testing.md). Record changes
  in the [changelog](CHANGELOG.md) and acceptance status in the
  [feature tracker](docs/OfficeFish-Feature-Tracker.md).

See [Architecture](docs/Architecture.md) for the source layout and native integration.
