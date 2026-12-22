# Local releases

Build on a Mac with Apple Command Line Tools. The first build downloads the pinned Sparkle binary and checks its SHA-256. No Xcode project, GitHub Pages or Actions required.

1. Bump `CFBundleShortVersionString` and increment `CFBundleVersion` in `Info.plist`. Add `docs/release-notes/<version>.md`.
2. Run `./test.sh`, commit and push to `main`.
3. Run `./release.sh --publish` with GitHub CLI authenticated. Omit `--publish` for local packaging in `.build/releases/v<version>/`.

The release Mac needs the Sparkle signing key for `dev.xinger.rack` in its login Keychain. Keep a secure backup. A new key cannot sign updates for existing installs. Building and testing from source need no signing key.

Each GitHub release contains a universal DMG for first installs, a signed ZIP for updates, a signed `appcast.xml` with embedded notes and SHA-256 checksums. The feed URL follows the latest release. The ZIP URL points to that exact version. The app itself is ad hoc signed.
