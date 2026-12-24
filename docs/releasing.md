# Releasing Pastry

The release workflow distributes Pastry as a zip on GitHub Releases and as a Homebrew cask in
[skalidindi/homebrew-tap](https://github.com/skalidindi/homebrew-tap):

```sh
brew install --cask skalidindi/tap/pastry
```

## Cut a release

1. Make sure `main` is green and has what you want to ship.
2. `git tag -a v0.2.0 -m "Pastry 0.2.0" && git push origin v0.2.0`

`.github/workflows/release.yml` then lints, tests, builds `Pastry.app`, zips it, makes a drag-to-Applications disk image (`scripts/dmg.sh`), signs the ZIP and verifies its signature against the app’s bundled public key. It prepares the Homebrew cask and runs a dry-run push before publishing the ZIP, the DMG and `appcast.xml` with generated notes. The DMG is a download convenience for people installing by hand. Sparkle updates and the cask still use the ZIP, so keep the ZIP unchanged. Both repository secrets are required.

The final tap push runs after publication so the cask points to a live download. A dry run checks Git push access but can’t guarantee that branch rules or concurrent changes will allow the final push. If that push fails, update the tap manually using the published ZIP’s version and SHA-256. Keep the published ZIP unchanged.

## How updates reach users

Pastry updates itself with [Sparkle](https://sparkle-project.org). The app reads
`https://github.com/skalidindi/pastry/releases/latest/download/appcast.xml`, which is the `appcast.xml` attached to
the newest release. It lists one item: the zip's URL, its build number, and an EdDSA signature. Sparkle checks the
signature against the public key in the app's Info.plist (`SUPublicEDKey`), then replaces the app. The feed only
works once the repository is public.

The build number (`CFBundleVersion`) is the commit count, so every build is newer than the last. Sparkle compares
build numbers, not versions.

Homebrew users can update with `brew upgrade` or in the app. Add `auto_updates true` to the cask so `brew upgrade`
doesn't fight the app's updater.

To try it first on your Mac: `mise run release 0.2.0` tags, builds, zips, and edits the cask in `../homebrew-tap`
(`TAP_DIR` to change). It pushes nothing, and prints what to do next.

## One-time setup

- **Update signing key.** `.build/artifacts/sparkle/Sparkle/bin/generate_keys` made the key pair. The private half
  lives in your login Keychain; the public half is `SPARKLE_PUBLIC_KEY` in `scripts/bundle.sh`. **Back the private
  key up** with `generate_keys -x sparkle.key` and keep the file in a password manager. If it is lost, installed
  copies can never verify another update. For CI, add the contents of that file as the secret
  `SPARKLE_PRIVATE_KEY`. A missing, invalid, or mismatched key stops publication.
- **Tap token.** Create a fine-grained personal access token with Contents: read and write on
  `skalidindi/homebrew-tap` only, and add it to this repo as the secret `TAP_GITHUB_TOKEN`
  (Settings → Secrets and variables → Actions). A missing token or failed tap push check stops publication.
- **Signing.** The current release workflow uses ad-hoc signing. Sparkle authenticates updates independently of Apple notarization. For first launch, follow the [README](../README.md#first-launch). Accessibility permission may need to be granted again after updates. Developer ID distribution would require importing a certificate in CI, setting `PASTRY_SIGN_IDENTITY`, notarizing the app, and stapling the ticket before creating the final ZIP.

## Check a release

```sh
brew update
brew install --cask skalidindi/tap/pastry
brew uninstall --cask --zap pastry   # removes the app, history, and settings
```

## The website

`site/` is deployed to Cloudflare as a Worker with static assets (`site/wrangler.jsonc`), at
`https://pastry.santoshk.me`. Cloudflare builds on every push, but **Settings → Build → Build watch paths** includes
only `site/*`, so changes elsewhere (the app, CI, docs) don't trigger a website build. That setting lives in the
Cloudflare dashboard, not in this repo.
