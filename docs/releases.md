# Local releases

Build on a Mac with Apple Command Line Tools. Publishing requires GitHub CLI with write access to the repo. GitHub Actions is not involved.

1. Update `CFBundleShortVersionString` and increment `CFBundleVersion` in `Info.plist`. Add `docs/release-notes/<version>.md`.
2. Run `./test.sh`, commit the changes and push `main`.
3. Run `./release.sh --publish`. It builds both architectures locally, verifies the packages and publishes a GitHub release tagged `v<version>` at the current commit.

For a local build only, run `./release.sh`. Find `rack.dmg`, `rack.zip` and `SHA256SUMS` in `.build/releases/v<version>/`. Both packages contain the same ad hoc signed app.
