# Publishing a release

1. Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`.
2. Generate the Xcode project and run the application tests.
3. Run `scripts/release.sh` to build, sign, notarize, package, and update `appcast.xml`.
4. Publish the stable GitHub release with its matching `dist/PrayerTimes-VERSION.zip`.
5. Commit `appcast.xml` on its own and push it only after step 4, so Sparkle clients can discover the published ZIP.
6. Synchronize the Homebrew tap with the published release:

   ```sh
   python3 scripts/update-homebrew.py
   ```

The Homebrew command requires Python 3 and an authenticated GitHub CLI (`gh`)
with write access to `lutfullahkabalak/homebrew-tap`. It downloads the actual
published ZIP, calculates SHA-256, compares it with GitHub's digest when available,
and updates only the cask version and checksum. It refuses draft/prerelease
releases and downgrades. An already-current cask produces no commit.

Use `--check` to verify without writing, or `--tag v1.0.2` to select a specific
published release. Check mode exits with status 1 when an update is needed.

Publishing a GitHub release automatically redeploys the website with direct
download links to the latest stable release ZIP. The Pages workflow resolves
these URLs before upload, so no manual website version update is needed. Publish the release asset before making it visible in appcast
or Homebrew; the local build ZIP alone is not sufficient for Homebrew updates.

## Mac App Store

The `PrayerTimesAppStore` scheme builds the same sources without Sparkle and without
sandbox exceptions (App Review 2.4.5). It shares the bundle identifier and version numbers.

1. Publish `docs/privacy.html` (push to `main`); the app and App Store Connect link to it.
2. The app record exists (app id `6851186059`, `com.lutfullahkabalak.prayertimes`):
   category Lifestyle, privacy "Data Not Collected" (check it against `docs/privacy.html`),
   privacy policy and support URLs.
3. Every upload needs a new `CURRENT_PROJECT_VERSION` in `project.yml`; then `xcodegen generate`.
4. In Xcode choose the `PrayerTimesAppStore` scheme, Product > Archive, then Distribute App >
   App Store Connect, team `NT667YPH5X`.
   From the terminal: `xcodebuild archive`, then `xcodebuild -exportArchive` with
   `-allowProvisioningUpdates` and an export options plist using method `app-store-connect`
   and destination `upload`. Archive with a derived data folder of its own, otherwise
   Sparkle from the GitHub build ends up in the package.
5. Screenshots must be 1280×800, 1440×900, 2560×1600 or 2880×1800. `scripts/snapshots.sh`
   captures the panel and settings with transparent corners as raw material.
