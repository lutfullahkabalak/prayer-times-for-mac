# Prayer Times — Project Context

## Overview
Native macOS menu bar app: current prayer period, countdown, panel with the six times, notifications.
Distributed on GitHub/Homebrew (Sparkle updates); submitted to the Mac App Store (in review).

## Owner's goals
- Must look and behave like a native Apple app; follow the Human Interface Guidelines
- Will be published on the Mac App Store

## Tech Stack
- Swift 6, AppKit life cycle (`@main enum`) + SwiftUI views, macOS 14+, XcodeGen (`project.yml`)
- Two app targets from one template: `PrayerTimes` (Sparkle) and `PrayerTimesAppStore`
  (`APPSTORE` flag, no Sparkle, no sandbox exceptions). `#if APPSTORE` lives only in `UpdateController`
- Data: ezanvakti.imsakiyem.com (Diyanet times), cached as JSON in Application Support

## Key Decisions
### Times
- Active prayer = current period, countdown = until it ends. Sunrise to Dhuhr is Güneş; midnight to Imsak is still Yatsı
- The API's `date` is **midnight UTC of a calendar day**, not an instant: use `DayTimes.startOfDay(in:)`, or places west of Greenwich shift by a day
- `/monthly` returns one calendar month. The next one is prefetched within 7 days of the month's end (`?startDate=`)
- District API: use `?stateId=` only (not `countryId&stateId`)
- Hijri month names come from the system except Turkish (the API only has tr/en)

### Menu bar and panel
- One 1 s timer in `MenuBarController` drives everything through `PrayerStore.tick`; views change only while the panel is open
- Left click: panel (NSPopover). Right/Control click: command menu
- No custom panel background: the popover material (Liquid Glass) must show. Size follows SwiftUI (`preferredContentSize`); no fixed heights
- `popover.appearance` is set to the app's, otherwise it takes the menu bar's, which depends on the wallpaper
- Opening/closing is not animated: `isShown` stays true during the closing animation and swallowed a quick second click
- View style belongs to the panel ("…" menu) and is mirrored in Settings
- `location.fill` arrow only when the place really is the current location
- Sky palettes are dark enough for white text; a test checks WCAG 4.5:1. Passed cards lose saturation, not opacity

### Settings
- Real window (`SettingsWindowController`, `NSTabViewController` toolbar style), one grouped `Form` per pane, applied immediately, last pane restored
- Notifications: two controls per prayer (at the time, reminder before) mapped onto the older stored format in `PrayerNotificationPreference`
- Launch at login reads the real `SMAppService` status and is never changed without a click. The panel offers it once

### Icon
- `Resources/AppIcon.icon` (Icon Composer, layered SVG: mihrab arches + crescent). Render: `ictool` inside Icon Composer.app
- `AppMark` asset = one-color glyph for the menu bar

### Other
- 14 languages in `L10n` tables; a test checks keys and placeholders. Unsupported system languages fall back to English. RTL for ar/fa/ur
- First launch: Istanbul, then the location prompt, then the notification prompt
- Automatic location is queried again after wake
- Sparkle: `appcast.xml` on `main` is the feed; private EdDSA key only in the login keychain. Needs `SUEnableInstallerLauncherService` and mach-lookup exceptions `-spks`/`-spki`
- `release.sh` re-signs Sparkle's nested tools and rewrites `appcast.xml`, which must be pushed. Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`

## "The app closes by itself" (reported 2026-12-23)
- **Not reproduced; root cause unproven.** No crash reports, 40 rapid UI rounds without a crash
- Ruled out: automatic termination. `LSApplicationWouldBeTerminatedByTALKey` is true for every windowless menu bar app and means nothing
- Closed exits: unlabeled one-click power button, no launch at login after a restart, hidden item when the menu bar is full (reopening the app now shows the panel or settings)
- If it happens again read `~/Library/Containers/com.lutfullahkabalak.prayertimes/Data/Library/Application Support/PrayerTimes/session-log.txt`:
  "UNEXPECTED END" = crash, kill or power loss; otherwise the line names who quit it

## Structure
```
Sources/PrayerTimes/
  App/        entry point, AppDelegate, AppMenu (commands and menus)
  Models/     Prayer, PrayerTimeCalculator, LocationModels, PanelViewStyle, MenuBarDisplayStyle
  Services/   API, store, cache, location, notifications, menu bar, L10n, SessionLog, updates
  Views/      PanelView, PrayerStyleViews, Settings/ (window + panes)
  Art/        SkyScene
Tests/PrayerTimesTests/  unit tests, BehaviorTests, StabilityTests (rapid UI use), SnapshotTests (opt-in)
```

## Build & Run
```bash
xcodegen generate
open PrayerTimes.xcodeproj
# Scheme: PrayerTimes
xcodebuild -scheme PrayerTimes -destination 'platform=macOS' build test
```

Tests run inside the app. Add `PRODUCT_BUNDLE_IDENTIFIER=com.lutfullahkabalak.prayertimes.dev` to keep
the installed app's settings untouched.

**Agent workflow:** After meaningful code changes, rebuild and relaunch without being asked:
```bash
./scripts/restart-app.sh
```
Script kills the running debug instance first, then builds and opens (plain `open` does not reload an already-running app).

## Releases
```bash
./scripts/release.sh   # builds Release universal, Developer ID signs, notarizes, staples
```
- Script picks the `Developer ID Application` identity from the keychain and derives the team id from it;
  signing settings are passed on the xcodebuild command line so debug builds stay ad-hoc
- Needs a notarytool profile, `prayertimes-notary` by default (override with `NOTARY_PROFILE`)
- Developer ID team is `NT667YPH5X` — **not** the `NHWD2G92F7` of the Apple Development cert;
  `notarytool store-credentials` needs the former
- Output: `dist/PrayerTimes-<version>.zip`, universal (x86_64 + arm64)
- `CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO` is required: the `build` action injects
  `com.apple.security.get-task-allow`, which notarization rejects outright (`archive` would strip it).
  The script greps the signed bundle for it before uploading
- Package with `ditto -c -k --keepParent <app> <zip>` (no `--sequesterRsrc`, which leaves a `__MACOSX` folder);
  verify the zip with `ditto -x -k` — plain `unzip` strips xattrs and breaks `codesign --deep --strict`
- Staple the `.app` **then** re-zip, otherwise the ticket is not in the shipped archive
- Verify like a downloader: extract, `xattr -w com.apple.quarantine …`, then `spctl -a -vvv -t exec`
  must report `source=Notarized Developer ID`
- First notarization on a fresh Developer ID took ~34 min; later ones are usually a few minutes
- v1.0.0 first shipped ad-hoc signed and **not notarized**; Gatekeeper on macOS 15+ showed the
  "could not verify… free of malware" dialog whose default button trashes the app. Re-released
  2026-08-02 notarized (`sha256 25ab434b…`)
- Right-click → Open no longer bypasses Gatekeeper on macOS 15+; the fallback is
  System Settings → Privacy & Security → Open Anyway, or `xattr -dr com.apple.quarantine`

## Docs
- `README.md` (English) at root; 13 translations in `docs/README.<lang>.md`, one per supported language
- Language nav bar at the top of every README; root uses `docs/screenshots/…`, translations use `screenshots/…`
- Screenshots in `docs/screenshots/`: `menubar`, `panel-cards`, `panel-list`, `panel-tiles`, `panel-grid`,
  `panel-rtl` (Arabic), `settings`, `settings-general`, `app-icon`
- Turkish set in `docs/screenshots/tr/` (same names, no `app-icon`/`panel-rtl`); only `README.tr.md` uses it
- Capture with `SNAPSHOT_MANUAL=1 ./scripts/snapshots.sh <folder> tr,en,ar` (Istanbul, both appearances, no Screen
  Recording permission needed because the app captures its own windows). `menubar.png` is still taken by hand
- App Store listing text, privacy answers and review notes: `docs/appstore/listing.md`; screenshots: `scripts/appstore-screenshots.py`
- `docs/privacy.html` is the privacy policy linked from the app; keep it in line with what the app really requests

## Known Issues / Investigation
- 2026-08-02: Fixed country match failure (`Turkey` vs `TÜRKİYE`) via `Resources/CountryAliases.json` + `CountryNameMapper` (ISO code first, then English aliases, then fuzzy `name`/`nameEn`). Covers ~200 ISO codes and common English aliases for Diyanet Turkish country names.

## Recent Changes
- 2026-12-23: Version 1.1.0 (build 4) published on GitHub, the update feed and Homebrew. App Store build uploaded the same day
- 2026-12-23: App Store Connect record created: app id `6851186059`, name "Prayer Times: Menu Bar" / "Namaz Vakitleri: Menü Çubuğu", SKU `prayertimes-mac`, free, 4+, 174 countries. China mainland is excluded: Apple asks for a Security Assessment report and an AIGC declaration there. Submitted for review the same day (Waiting for Review), automatic release after approval. Owner's declarations: has the rights to the third-party content; not a trader under the EU DSA (this setting is account-wide)
- 2026-12-23: New icon, panel, menus and settings window after the HIG; App Store target; session log; UTC day fix
- 2026-10-01: Version 1.0.3 (build 3) — refresh prayer data even when automatic location is unchanged; check freshness every minute and after wake in both location modes. Missing current-day data triggers a fetch instead of displaying an old day. Cancelled countdown timers exit cleanly. All 15 tests pass, including the live monthly API test.
- 2026-09-26: Version 1.0.2 (build 2) — signed release that includes in-app update checks
- 2026-09-26: In-app update check via Sparkle. Settings > General “Güncellemeleri denetle”; a check on each launch and every 24 hours while running. Feed is `appcast.xml`
- 2026-09-26: Version 1.0.1 — location picker, wake refresh, Güneş countdown, signed release
- 2026-09-26: Automatic location is queried again when the Mac wakes from sleep
- 2026-09-26: Automatic location search no longer stays on “Konum aranıyor…”. GPS, geocoding, and Diyanet requests time out; a second search cannot start while one is running
- 2026-09-26: After sunrise until Dhuhr, the active countdown is on Güneş (until Öğle). İmsak stays active only until sunrise
- 2026-08-02: Added `scripts/release.sh` and re-released v1.0.0 notarized, after the ad-hoc build was
  trashed by Gatekeeper on download; release notes no longer mention the quarantine workaround
- 2026-08-02: Published GitHub release v1.0.0 with the packaged app and install notes
- 2026-08-02: Turkish README now uses Turkish-language screenshots (`docs/screenshots/tr/`)
- 2026-08-02: GitHub README with screenshots + 13 translated READMEs in `docs/`; repo pushed to
  `github.com/lutfullahkabalak/prayer-times-for-mac`
- 2026-08-02: Menu bar display config — Settings > General: icon source (none/prayer/app mono/app color), show prayer name toggle, time display (remaining/next time/none); defaults preserve prior behavior
- 2026-08-02: Country geocode→Diyanet mapping (`CountryAliases.json`, ISO + English aliases); LocationResolver uses CountryNameMapper
- 2026-08-02: Include Sunrise (Güneş) in notifiable prayers / notification settings
- 2026-08-02: Per-prayer notification settings (enable, at-time, pre-alert minutes per prayer)
- 2026-08-02: Close popover when another menu-bar item is clicked (global mouse monitor)
- 2026-08-02: Fixed late prayer notifications; restructured notification copy across all 14 languages
