# Jalon

Jalon is a private iPhone journal for habits, weekly goals, and life events. Track time since a starting point, log slips or sessions, and review your progress in a calendar or charts. Jalon supports local reminders, a Home Screen and Lock Screen widget, and optional protection with Face ID or your device passcode.

## Requirements

- Xcode 27.2 and the iOS 27.2 SDK
- iPhone or iOS simulator running iOS 26 or later
- XcodeGen if you need to regenerate the checked-in project

## Build and run

Open `Jalon.xcodeproj`, select the **Jalon** scheme, choose an iPhone simulator, and press Run. The project uses SwiftUI, Swift Charts, and WidgetKit and has no third-party dependencies.

For a physical device, create `Config/Local.xcconfig` with your own signing settings. Git ignores this file.

```xcconfig
DEVELOPMENT_TEAM = YOUR_TEAM_ID
JALON_BUNDLE_ID = com.example.jalon
```

Use **JalonDevice** to run the app without the widget or App Groups. For **Jalon**, register the app ID and its `.widgets` extension ID with your Apple Developer team. Enable the same App Group on both IDs. The default group is `group.` followed by the app bundle ID. Set `JALON_APP_GROUP` in the local config to use a different registered group.

The bundle ID determines which local app container iOS opens. To update an existing installation in place, use its original bundle ID and signing team. If you install with a different identifier, use **Settings → Local data** to export a journal from the old installation and import it into the new one.

## Development

Edit `project.yml` and run `xcodegen generate` when changing the project structure. Run **Product → Test** on the **Jalon** scheme with an iPhone simulator for the Swift Testing and XCTest suites.

The app follows the iOS app language, with English as the fallback. It ships in English, French, Spanish, German, Italian, Brazilian Portuguese, and Dutch. Set **Application Language** under the Xcode scheme’s **Run → Options** to preview a language. **Application Region** lets you check number and date formats separately.

See the [contribution guide](CONTRIBUTING.md) for details about the catalogs, presets, and test data. See the [changelog](CHANGELOG.md) for release history.

## Privacy

Jalon stores your journal on your iPhone. It has no accounts, analytics, or server. You can export and import JSON through Files. See the [privacy policy](PRIVACY.md) for details.

## License

Jalon is available under the [MIT License](LICENSE).
