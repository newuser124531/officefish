# Installation and updates

OfficeFish targets Sailfish OS 5.2 on 64-bit ARM devices (`aarch64`).
Check your Sailfish OS version in **Settings → About product**.

## Harpoon

1. On the phone, open [Harpoon Releases](https://github.com/JuhaniLehtimaeki/Harpoon/releases/latest).
   Download the ARM64 Harpoon RPM for Sailfish OS 5.1 and later.
2. Enable **Allow untrusted software** in **Settings → Untrusted software**.
   Open the downloaded RPM in **Settings → Transfers** and confirm installation.
   See the [Harpoon installation guide](https://github.com/JuhaniLehtimaeki/Harpoon#installing).
3. Open Harpoon, pull down its app list and choose **Add app**. Paste
   `https://github.com/newuser124531/officefish`.
4. Open the OfficeFish entry and tap **Install**. Return to the same entry
   for stable updates. Enable prereleases in the OfficeFish entry's settings
   when you want to try a test build.

## Direct from GitHub

1. Open [the latest stable release](https://github.com/newuser124531/officefish/releases/latest)
   on your phone and download the `harbour-officefish-…aarch64.rpm` asset.
   The [release history](https://github.com/newuser124531/officefish/releases)
   contains older versions and prereleases.
2. If the release includes `SHA256SUMS`, compare the RPM's SHA-256 digest
   with its entry in that file. Use `sha256sum` on Sailfish OS or Linux, or
   `shasum -a 256` on macOS.
3. Enable **Allow untrusted software** in **Settings → Untrusted software**,
   then tap the downloaded RPM in **Settings → Transfers** and confirm.
   See [Sailfish OS package installation help](https://docs.sailfishos.org/Support/Help_Articles/System_Monitor/).
4. Open **OfficeFish** from the app grid. Repeat with a newer RPM to update.
   You can turn off **Allow untrusted software** after manual installation.

See [Development](../DEVELOPMENT.md) for building from the matching source
archive and installing over SSH.
