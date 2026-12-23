# Upstream sources and licences

Copyright © 2026 OfficeFish contributors. OfficeFish is distributed under the
[GNU Affero General Public License, version 3](LICENSE). It comes without
warranty. Its native Sailfish interface and offline packaging use Euro-Office.
Euro-Office is based on [ONLYOFFICE](https://github.com/ONLYOFFICE), originally
developed by Ascensio System SIA. The upstream components retain their own
copyright and licensing terms. The core copyright header records the original
attribution and [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
terms for upstream graphical and documentation assets where applicable.

## Source for a release

The source archive attached beside the RPM on the
[OfficeFish release page](https://github.com/newuser124531/officefish/releases)
contains the app source, Sailfish packaging, build scripts and tests used for
that RPM. The source and RPM are listed together in `SHA256SUMS`. Follow
[DEVELOPMENT.md](DEVELOPMENT.md) to rebuild the app with the pinned inputs
below.

The offline engine uses the revisions from
[Euro-Office MobileEditors](https://github.com/Euro-Office/MobileEditors/tree/ced15ba48c035ce4b5901961e44ac49604989b98).
OfficeFish builds the C++ engine wrapper and the editor JavaScript, and
packages the pinned ARM64 core build that runs them locally.

| Bundled component | Matching source and build inputs |
| --- | --- |
| Euro-Office core, including the converter, runtime libraries and PDF character maps | [Core source](https://github.com/Euro-Office/core/tree/19b0e394daeaa21457ccdc5d8ebfaaa91449b725), [build scripts](https://github.com/Euro-Office/core/tree/19b0e394daeaa21457ccdc5d8ebfaaa91449b725/scripts), [vcpkg dependencies](https://github.com/Euro-Office/core/blob/19b0e394daeaa21457ccdc5d8ebfaaa91449b725/vcpkg.json), [dependency registries and pins](https://github.com/Euro-Office/core/blob/19b0e394daeaa21457ccdc5d8ebfaaa91449b725/vcpkg-configuration.json), [third-party notices](https://github.com/Euro-Office/core/blob/19b0e394daeaa21457ccdc5d8ebfaaa91449b725/3DPARTY.md), [licence texts](https://github.com/Euro-Office/core/tree/19b0e394daeaa21457ccdc5d8ebfaaa91449b725/LICENSES) |
| Euro-Office C++ editor engine | [editors-engine source and build files](https://github.com/Euro-Office/editors-engine/tree/10d091199fe1449378a691ac5b6a5ddbd1b4f4a4) |
| Editor JavaScript, themes, SmartArt and chart assets | [sdkjs source and build files](https://github.com/Euro-Office/sdkjs/tree/052ea87a23667d98541df4f5ed28e6b016d6fcca), [sdkjs third-party notices](https://github.com/Euro-Office/sdkjs/blob/052ea87a23667d98541df4f5ed28e6b016d6fcca/3DPARTY.md), [sdkjs-forms source](https://github.com/Euro-Office/sdkjs-forms/tree/114db448704965637c17a9c381e0e7d062a1187c), [OfficeFish webpack configuration](scripts/sdk-webpack.cjs), [audited npm shrinkwrap](packaging/sdkjs-build-shrinkwrap.json) |
| Fonts and font index | [core-fonts source and font licences](https://github.com/Euro-Office/core-fonts/tree/038caeb8d884ad0ef9805afee1074b41f0f630ca). OfficeFish excludes `ASC.ttf` and builds the font index from the remaining fonts. |
| Blank DOCX and PPTX templates, and ODP derived from the blank PPTX | [Document templates](https://github.com/Euro-Office/document-templates/tree/7cb6934e648d6d4dacd12aa260286e030cc0883c) |
| V8 14.6.202.34 | [Source and licence](https://github.com/v8/v8/tree/14.6.202.34), [core build recipe](https://github.com/Euro-Office/core/blob/19b0e394daeaa21457ccdc5d8ebfaaa91449b725/Common/3dParty/v8/nc-build.py) |
| ICU 74.2 | [Source and licence](https://github.com/unicode-org/icu/tree/release-74-2), [core build recipe](https://github.com/Euro-Office/core/blob/19b0e394daeaa21457ccdc5d8ebfaaa91449b725/Common/3dParty/icu/nc-build.py) |
| Hunspell | [Core dependency source and licences](https://github.com/hunspell/hunspell/tree/v1.7.2), [editor wrapper dependency source and licences](https://github.com/hunspell/hunspell/tree/8a2fdfe5a6bb1cbafc04b0c8486abcefd17ad903) |
| Code diagnostics and Markdown parsing | [Tree-sitter 0.24.7](https://github.com/tree-sitter/tree-sitter/tree/v0.24.7), [Tree-sitter Python grammar 0.23.6](https://github.com/tree-sitter/tree-sitter-python/tree/v0.23.6), [MD4C 0.5.2](https://github.com/mity/md4c/tree/release-0.5.2). Their C sources and original licence notices are in [third_party](third_party/). |

The [ARM64 core build manifest](https://s3.eu-central-4.ionoscloud.com/eo-build-assets/core/main/linux-arm64/desktop/03922a199b8faa5171454ebfe7a40e1784b7741d.json)
corresponds to Git source tree `03922a199b8faa5171454ebfe7a40e1784b7741d`.
The SDK builder verifies the source tree and the SHA-256 of the downloaded
core archive. The core build recipes and dependency pins are linked in the
table. Node.js and the npm dependencies build the JavaScript and run the test suite.
The OfficeFish shrinkwrap updates vulnerable versions in the upstream build
tree. The build audits that lock before reusing or generating editor bundles,
writes the report to `out/npm-audit.json`, and installs dependencies without
running package lifecycle scripts. The RPM contains the generated editor
assets and native runtime.

## Installed notices

The RPM installs licence and attribution files from the pinned upstream
sources and from the core and JavaScript distributions under
`/usr/share/licenses/harbour-officefish/`. It preserves relative paths for
nested files, including the core `LICENSES/` directory and the notices for
individual font families. The bundled fonts also retain their embedded
copyright and licence metadata. [Additional runtime notices](packaging/notices/)
preserves the original licence texts for V8, ICU and the core Hunspell build.
`engine-runtime-files.txt` lists the staged runtime files. About OfficeFish links to the tagged release and these credits.

The Word 97 file in `tests/fixtures` contains two original plain-text test
paragraphs. It is included in the source archive for the round-trip tests.


## Local engine patch

[`packaging/patches/protected-documents.patch`](packaging/patches/protected-documents.patch)
passes PDF passwords to the engine's native reader and uses the upstream
Office format checker to recognise password-protected OOXML. The engine links
to the bundled `libx2tlib.so`, which supplies that checker. The build applies
the patch to a temporary copy of the exact pinned editors-engine source and
keeps the original checkout available for integrity checks.

[`packaging/patches/editor-controls.patch`](packaging/patches/editor-controls.patch)
connects additional native controls to the pinned editor APIs for text case,
spacing, paragraph indentation, comment editing and spreadsheet merge checks.

[`packaging/patches/converter-process.patch`](packaging/patches/converter-process.patch)
passes an application-owned x2t process callback to the pinned core and uses
the same callback for converter tasks that editors-engine starts directly.
The command-line renderer retains the upstream default.

[`packaging/patches/pdf-controls.patch`](packaging/patches/pdf-controls.patch)
adds native editor access to PDF form and annotation state.
[`packaging/patches/pdf-page-layout.patch`](packaging/patches/pdf-page-layout.patch)
routes page moves and rotation through the pinned editor's page locks and
history actions.

## Source diagnostics

- [Tree-sitter JavaScript v0.23.1](https://github.com/tree-sitter/tree-sitter-javascript/tree/v0.23.1)
  and [TypeScript v0.23.2](https://github.com/tree-sitter/tree-sitter-typescript/tree/v0.23.2)
  supply the offline JavaScript, JSX, TypeScript and TSX grammars. The original MIT
  licence notices are in the corresponding directories in third_party.
- [LibYAML 0.2.5](https://github.com/yaml/libyaml/tree/0.2.5) supplies the YAML event
  parser. Its MIT licence is in third_party/libyaml/License.
- [toml++ 3.4.0](https://github.com/marzer/tomlplusplus/tree/v3.4.0) supplies the TOML
  parser. Its MIT licence is in third_party/tomlplusplus/LICENSE.

## Example document attribution

The DjVu example `tests/fixtures/outline-sample.djvu` is the
[contents.djvu fixture from FjordOffice](https://github.com/fsilye/harbour-fjordoffice/blob/f77b7ad66c0810a0ac915e59eac6aa9d050946dd/tests/files/contents.djvu).
Copyright © 2026 Frank Paul Silye. Distributed under the GNU AGPL v3 only.
