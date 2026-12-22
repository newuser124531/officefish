# Development

OfficeFish targets the Sailfish OS 5.2.0.15 ARM64 SDK and Qt 5.6.3. The
Sailfish Docker image must already be available locally. The build defaults to
the saved SDK image ID. Set `OFFICEFISH_SDK_IMAGE` to an installed image name
or ID to select it explicitly. The SDK image used for this release is
`ghcr.io/sailfishos-open/docker-sailfishos-builder-aarch64:5.2.0.15`.
Build dependencies come from the SDK’s configured repositories, and the first
build downloads the pinned inputs listed in [UPSTREAM.md](UPSTREAM.md).

## Build and install

Run these commands from an extracted source ZIP or a Git checkout.

```sh
bash scripts/build-on-mac.sh
```

The build writes the ARM64 RPM, the source archive used by rpmbuild and
`build.log` under `out/`. It can reuse
dependencies from previous OfficeFish builds in `~/Developer`.
The SDK build audits the pinned npm build dependencies and writes
`out/npm-audit.json`. It also runs format and engine checks during RPM packaging. Set
`OFFICEFISH_DEBUG_SMOKE=1` when invoking the build to collect an engine
backtrace if these checks crash.

With Developer Mode and SSH enabled on the Jolla, set
`JOLLA_SSH_TARGET` to the phone’s SSH target in `defaultuser@host` form.

```sh
bash scripts/install-on-jolla.sh "$JOLLA_SSH_TARGET"
```

The script verifies the transferred RPM before upgrading the package. If a
separately installed OfficeFish Android companion still appears in Android
choosers after upgrading, uninstall that companion from the Jolla’s app
settings. Opening Android attachments through LinkFish is a separate
integration.

## Native integration

The desktop entry registers supported MIME types for **Open with** and
Sailfish sharing. A native caller can use the system file-opening mechanism
or send a local file URI to the following session D-Bus endpoint. The app
needs read access to that file.

| D-Bus field | Value |
| --- | --- |
| Service | `newuser124531.harbour-officefish` |
| Object | `/newuser124531/harbour_officefish` |
| Interface | `org.freedesktop.Application` |
| Method | `Open(as uris, a{sv} platform_data)` |

## Source layout

- `qml/` contains the Silica launcher, editor and document controls.
- `src/activation.cpp` handles incoming local files. `src/office.cpp` exposes
  document state and render tiles to QML. `src/documentworker.cpp` owns the
  editor engine on a worker thread and handles saves and conversion.
- `src/sourcefile.cpp` and `src/sourcestyler.cpp` handle source files and
  Markdown. Third-party parsers and their notices are in `third_party/`.
- `packaging/` defines the package and desktop integration. The RPM spec
  defines the release version, build checks and runtime dependencies.
- `scripts/` stages dependencies, builds the RPM and publishes releases.
  `tests/` contains format round-trip checks and PDF editing fixtures.

The worker serialises engine access and stages writes before committing
them. The UI receives state and images through queued signals. Both existing
file replacement and creation of a new copy take place on the destination
filesystem.

## Device checks

Open local samples in airplane mode. Check native **Open with** and
**Open in OfficeFish** with OfficeFish closed and already running. Edit and
reopen a DOCX, enter a reference formula in XLSX or ODS, add and edit a PDF
note, and switch between Markdown code and preview. Verify the unsaved-changes
prompt, recent files after restart, and share and print handoff.

Collect relevant logs using the Jolla’s SSH address. Review the output for
file paths or other private details before sharing it.

```sh
ssh "$JOLLA_SSH_TARGET" 'journalctl --user -b --no-pager | grep -Ei "harbour-officefish|officefish" | tail -80'
```

## Maintainer releases

With GitHub CLI signed in as the repository owner, run the following command
to build and publish a prerelease to the private `officefish-dev` repository.
The script checks its visibility and tags the matching source commit.

```sh
bash scripts/release-on-mac.sh
```

For a source-only update to the development repository, use
`bash scripts/publish-private.sh`. The public `officefish` repository
carries stable releases. Publish the exact RPM source archive and checksums
alongside its RPM. Update `Version` in the RPM spec for each release.
