# Architecture

OfficeFish uses Sailfish Silica and Qt Quick for its native interface. A
C++ worker manages Euro-Office sessions and the local converter. Source
files have a separate editor with local parsing and previews.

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
- `src/recovery.cpp` owns the private draft store. Each checkpoint writes
  the document before atomically updating its manifest. Recovery keeps the
  original file's fingerprint and excludes passwords from the manifest.
- `packaging/` defines the package and desktop integration. The RPM spec
  defines the release version, build checks and runtime dependencies.
- `scripts/` stages dependencies, builds the RPM and publishes releases.
  `tests/` contains format round-trip checks and PDF editing fixtures.

The worker serialises engine access and stages writes before committing
them. The UI receives state and images through queued signals. Both existing
file replacement and creation of a new copy take place on the destination
filesystem.

See [Upstream sources and licences](../UPSTREAM.md) for the engine versions
and [Privacy](Privacy.md) for data and permissions.
