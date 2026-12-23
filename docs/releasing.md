# Releasing Pastry

Pastry ships as a zip on GitHub Releases and as a Homebrew cask in
[skalidindi/homebrew-tap](https://github.com/skalidindi/homebrew-tap):

```sh
brew install --cask skalidindi/tap/pastry
```

## Cut a release

1. Make sure `main` is green and has what you want to ship.
2. `git tag -a v0.2.0 -m "Pastry 0.2.0" && git push origin v0.2.0`

`.github/workflows/release.yml` then lints, tests, builds `Pastry.app`, zips it, signs the Sparkle update feed
(`appcast.xml`), creates the GitHub release with generated notes, and updates `Casks/pastry.rb` in the tap with the
new version and sha256.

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
  `SPARKLE_PRIVATE_KEY`. Without the secret, releases publish with no `appcast.xml` and the workflow warns.
- **Tap token.** Create a fine-grained personal access token with Contents: read and write on
  `skalidindi/homebrew-tap` only, and add it to this repo as the secret `TAP_GITHUB_TOKEN`
  (Settings → Secrets and variables → Actions). Without it the release still publishes, and the workflow warns
  that the cask wasn't updated.
- **Signing.** Builds are signed with `$PASTRY_SIGN_IDENTITY` if set, otherwise ad-hoc. An ad-hoc or Apple
  Development build is not notarized, so macOS blocks its first launch on other Macs, and Accessibility access
  resets after each update. Until there is a Developer ID certificate, tell users to run
  `xattr -dr com.apple.quarantine /Applications/Pastry.app`. With a certificate, add it to the workflow as a
  secret, sign in `scripts/bundle.sh`, then notarize with `xcrun notarytool` and staple the ticket.

## Check a release

```sh
brew update
brew install --cask skalidindi/tap/pastry
brew uninstall --cask --zap pastry   # removes the app, history, and settings
```
