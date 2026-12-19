# Security Policy

## Supported versions

Security fixes are intended for the latest published stable release of SkipBar. Please update to the latest release before reporting an issue when it is safe to do so.

## Reporting a vulnerability

If you discover a security or privacy issue in SkipBar, please report it privately.

- Use the [GitHub Security tab](https://github.com/roykeyframe/SkipBar/security) if private vulnerability reporting is available.
- If that option is unavailable, contact the maintainer privately via [LinkedIn](https://www.linkedin.com/in/abderahmaneaz/).

Please include the SkipBar version, macOS version, affected browser (if relevant), a description of the issue, its potential impact, and steps to reproduce it safely.

Do not include passwords, tokens, private browsing data, or other sensitive personal information. Please avoid posting exploitable details in public GitHub issues while the issue is being investigated. Ordinary bugs and feature requests can be submitted through [GitHub Issues](https://github.com/roykeyframe/SkipBar/issues).

SkipBar is maintained independently; response and remediation times may vary.

## Security and privacy

SkipBar requires macOS Accessibility access to inspect supported YouTube players and activate the Skip button. This is a broad system permission and can be revoked at any time in System Settings.

The application runs locally and makes no network requests. Diagnostic logging is disabled by default. For installation, permission and checksum information, see the [README](README.md).

Official downloadable releases are ad hoc signed and are not notarized by Apple. A SHA-256 checksum accompanies each release; it verifies file integrity against the published release, not the identity of the publisher. Keep Gatekeeper enabled and do not override warnings that identify malware or damaged files.
