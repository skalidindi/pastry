# Security

## Reporting a vulnerability

Please report it privately through [GitHub's private vulnerability reporting](https://github.com/skalidindi/pastry/security/advisories/new) on this repository. Do not open a public issue for it.

Include what you found, the steps to reproduce it, and the macOS and Pastry versions. You can expect a first reply within a week.

## What Pastry protects

- History stays on your Mac, in the folder shown in Settings → History → Storage. Pastry has no server and no accounts.
- Copies marked `org.nspasteboard.ConcealedType` or `TransientType`, and copies from ignored apps, are never recorded.
- The `pastry` command is read-only and refuses to run unless Settings → Integrations → "Allow AI tools to read history" is on.

See [docs/ai-search.md](docs/ai-search.md) for what AI tools can read.
