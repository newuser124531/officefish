# OfficeFish

OfficeFish is a native, offline office suite for Sailfish OS. Create, read and
edit local documents, spreadsheets, presentations, PDFs and source files
from a single library.

## Features

- Format text documents, work with tables, and review comments and changes.
- Edit spreadsheets with formulas, cross-sheet references and charts.
- Create and present slide decks, edit speaker notes and export PDF handouts.
- Read and annotate PDFs, fill supported forms and add a drawn signature.
- Edit text, Markdown and source files with syntax highlighting and local
  diagnostics. Preview Markdown and HTML offline.
- Resume reading from the last position, recover unsaved drafts and share
  files through Sailfish OS.

See [Compatibility](docs/Compatibility.md) for the supported formats and save options.

## Installation

**Harpoon.** Install the matching RPM from
[Harpoon Releases](https://github.com/JuhaniLehtimaeki/Harpoon/releases/latest).
Open Harpoon, pull down the app list, select **Add app** and paste
`https://github.com/newuser124531/officefish`. Open the OfficeFish entry and
install or update to the stable release. Enable prereleases in the OfficeFish
entry when you want to test a development build.

**GitHub.** Download the ARM64 RPM from
[the latest stable OfficeFish release](https://github.com/newuser124531/officefish/releases/latest)
on your Sailfish device and open the download in **Settings → Transfers**.
OfficeFish targets Sailfish OS 5.2 on ARM64.
See [Installation and updates](docs/Installation.md) for the full steps.

## Getting Started

Open OfficeFish from the app grid and choose **Open file**, **Create document**
or a recent file. Tap **Edit** to make changes and **Done** to return to
reading. The [user guide](docs/User-guide.md) covers the editor, file options
and workflows shown in the [screenshot gallery](https://github.com/newuser124531/officefish/tree/main/screenshots).

## Development and maintenance

- I developed my contributions with AI assistance.
- I'm not a software developer by profession.
- I will maintain and update OfficeFish.

That disclosure applies to my contributions.

OfficeFish is provided without warranty, to the extent permitted by law.
The full terms are in the [licence](LICENSE). Please report reproducible
problems through [GitHub Issues](https://github.com/newuser124531/officefish/issues).

## Credits and licence

OfficeFish is an independent, unofficial project. It uses Sailfish Silica,
Qt Quick, C++ and the [Euro-Office](https://github.com/Euro-Office) editing
engine, which is based on [ONLYOFFICE](https://github.com/ONLYOFFICE) by
Ascensio System SIA. OfficeFish is unendorsed by Jolla, Euro-Office and
ONLYOFFICE. Trademarks and media rights belong to their respective owners.

OfficeFish source is licensed under the GNU Affero General Public License
version 3 only (`AGPL-3.0-only`). Bundled components retain their own
licences and notices. See [LICENSE](LICENSE) and [UPSTREAM.md](UPSTREAM.md).

## Documentation

| Using OfficeFish | Developing OfficeFish |
| --- | --- |
| [Installation and updates](docs/Installation.md) | [Build and release](DEVELOPMENT.md) |
| [User guide](docs/User-guide.md) | [Architecture](docs/Architecture.md) |
| [Screenshots](https://github.com/newuser124531/officefish/tree/main/screenshots) | [Maintenance](DEVELOPMENT.md#maintenance) |
| [Language coverage](docs/Languages.md) | [Dependencies](UPSTREAM.md) |
| [Compatibility](docs/Compatibility.md) | [Contributing](CONTRIBUTING.md) |
| [Privacy](docs/Privacy.md) | [Security](SECURITY.md) |

[Changelog](CHANGELOG.md) · [Third-party notices](UPSTREAM.md)
