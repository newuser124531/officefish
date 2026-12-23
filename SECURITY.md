# Security

Use **Report a vulnerability** in the repository's **Security** tab when
that option is available. Otherwise, open an issue asking for a private
reporting channel and keep sensitive details out of the issue.
See [GitHub's private reporting guide](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/report-privately).

Include the affected release, Sailfish OS version, the observed impact and
the steps needed to investigate. Remove personal information from sample
documents and logs. Ordinary bugs belong in
[GitHub Issues](https://github.com/newuser124531/officefish/issues).

The build verifies pinned dependencies, audits the editor's locked npm
build dependencies and runs format and engine checks. The release process
scans the package and publishes SHA-256 checksums alongside the RPM and
source. See [Upstream sources and licences](UPSTREAM.md) and
[Development](DEVELOPMENT.md).
