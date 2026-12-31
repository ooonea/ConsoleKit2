# Stride: App Store kit

Everything needed to publish Stride, except the parts only the account holder can do.

## What is ready

| Item | Where |
| --- | --- |
| App Store build with HealthKit, App Groups, and the widget | Open `Passi.xcodeproj` in Xcode with a paid team |
| SideInstaller build without paid entitlements | `Scripts/build-ipa.sh` produces `dist/Stride-<version>-<build>.ipa` |
| Privacy manifest | `Passi/PrivacyInfo.xcprivacy`, `StrideWidget/PrivacyInfo.xcprivacy` |
| Listing texts in English | `AppStore/listing-en.md` |
| Privacy policy, ready to publish on a web page | `AppStore/privacy-policy.md` |
| Review notes | `AppStore/review-notes.md` |
| Languages | `Passi/Localizable.xcstrings`, one entry per iPhone system language |

## Steps for the account holder

1. Enroll in the Apple Developer Program and wait for Apple to approve the account.
2. In Xcode, open `Passi.xcodeproj`, select the **Passi** target, and under Signing & Capabilities choose the team. Repeat for **StrideWidget**.
3. In Certificates, Identifiers & Profiles, or automatically through Xcode, make sure the App ID `app.passi.counter` has **HealthKit** and **App Groups** with `group.app.passi.counter`, and the widget ID `app.passi.counter.widget` has the same App Group.
4. In App Store Connect, create the app: platform iOS, name **Stride**, primary language English, bundle ID `app.passi.counter`, SKU `stride-ios`.
5. In Xcode choose Product > Archive, then Distribute App > App Store Connect > Upload.
6. Fill in the listing with `listing-en.md`, upload the screenshots from `AppStore/screenshots/` once they are generated, and paste the privacy policy URL.
7. App Privacy: answer **No, we do not collect data**.
8. Price: choose the price tier. Agreements, Tax, and Banking must be complete before a paid app can be sold.
9. Submit for review.

## Still to decide

- The price.
- The support URL and the privacy policy URL. Both must be public web pages.
- Whether the seller name is a personal name or a company.
