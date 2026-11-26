# Contributing to Jalon

Use English for source strings, code comments, documentation, and test fixtures. Describe the behavior you changed and how you verified it when opening a pull request. Use synthetic journals and screenshots when reporting issues.

## Localizations

- Edit `Resources/Localizable.xcstrings` in Xcode for app, preset, reminder, widget, and accessibility copy. Edit `Resources/InfoPlist.xcstrings` for the Face ID permission prompt.
- Use SwiftUI’s localized text APIs for literal view labels and `String(localized:)` where a framework or model requires a `String`. Keep interpolation inside the localized string, use plural variations for counts, and use Foundation formatters for numbers, dates, and durations.
- `Resources/catalog.json` holds the built-in presets, milestone thresholds, and animation settings. Preset display strings use English values as catalog keys. If you add or rename one, add or update its manually managed String Catalog entry in every supported language. Preset IDs and choice IDs are stable. Existing trackers keep the names, prompts, and choices saved with their journals.
- Preview affected screens in Xcode with a supported language and region. Check longer labels and Dynamic Type where the layout is tight.

## Project files

Generate `Jalon.xcodeproj` from `project.yml` using XcodeGen after adding or removing source files. Keep exports, personal fixtures, signing credentials, and local Xcode settings outside the committed files. The script at `Design/AlternateIcons.swift` regenerates the alternative app icons and previews when run from the project root.
