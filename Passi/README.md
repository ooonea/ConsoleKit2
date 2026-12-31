# Stride

A minimal step counter for iPhone, formerly called Passi. A fading intro to choose the goal, today’s steps, the last 7 days, a 30-day history, achievements, widgets, local notices, an accent color chosen by tapping Stride, and an appearance icon that cycles Light, OLED, and Auto. The icon shows the current mode. Light keeps the paper look, OLED is true black, and Auto follows the iPhone. The home date uses the iPhone language’s abbreviated weekday and month.

Stride reads steps from Apple Health when allowed, which includes Apple Watch, and otherwise from the iPhone motion sensor. The interface follows the iPhone language and is translated into every system language iPhone supports.

## Builds

- **App Store:** open `Passi.xcodeproj` in Xcode with a paid team. This build includes HealthKit, App Groups, and the widget. See `AppStore/README.md`.
- **SideInstaller:** run `./Scripts/build-ipa.sh` on a Mac with Xcode. The IPA is named from the display name, version, and build, for example `dist/Stride-2.0-4.ipa`. Free Apple IDs cannot sign HealthKit or App Groups, so this build counts steps with the motion sensor only.

The bundle identifier stays `app.passi.counter`, so SideInstaller installs Stride as an update of Passi and keeps the saved goal.

## Simulator

The simulator has no motion sensor. In Debug, launch with `-PassiDemo` to see the interface with sample data. The intro is skipped in that demo.

The 18:00 reminder is a local notification. It does not need a paid Apple Developer account, and it works in the SideInstaller build after you allow notifications. Stride schedules the next two weeks of reminders in advance, so they keep arriving if the app stays closed. A scheduled reminder does not store a step count. Before a notice is shown, Stride reads the current steps: the 18:00 notice appears only while steps are still missing and then shows that live remainder, the goal notice appears once when the daily goal is reached, and a badge notice appears when a new achievement unlocks.

## Privacy

Data stays on the device. No account, no network, no ads, no tracking.
