# iPhone app through TestFlight

Members with an iPhone install the native Choreban app through [TestFlight](https://developer.apple.com/testflight/), using the Household's existing Apple Developer account. Choreban is not published on the App Store.

These steps are done by hand by whoever owns the Apple Developer account. They need a Mac with Xcode and Flutter installed, signed in to that account in Xcode.

## What is already set up in the project

| Setting | Value | Where |
| --- | --- | --- |
| Bundle identifier | `com.codepup.choreban` | `app/ios/Runner.xcodeproj` (`PRODUCT_BUNDLE_IDENTIFIER`) |
| Name on the Home Screen | Choreban | `app/ios/Runner/Info.plist` (`CFBundleDisplayName`) |
| Version and build number | from `version:` in `app/pubspec.yaml` (`0.1.0+1` is version 0.1.0, build 1) | `app/pubspec.yaml` |
| Plain HTTP to the home server | allowed (`NSAppTransportSecurity` > `NSAllowsArbitraryLoads`) | `Info.plist` |
| Local network permission text | "Choreban connects to your Household's server on your home network." (`NSLocalNetworkUsageDescription`) | `Info.plist` |
| Export compliance | no non-exempt encryption (`ITSAppUsesNonExemptEncryption` = NO), so App Store Connect doesn't ask on every upload | `Info.plist` |
| Signing team | `DEVELOPMENT_TEAM` in the Xcode project, with automatic signing | `app/ios/Runner.xcodeproj` |

Why plain HTTP is allowed for every address: the server address is whatever the Household uses (an IP such as `http://192.168.1.20:8080`, a `.local` name, or a Tailscale name such as `http://<machine-name>:8080`), and Choreban has no sign-in and runs only on a trusted network ([ADR 0002](./adr/0002-no-sign-in-trusted-network.md)). See [deployment.md](./deployment.md) for running the server.

## 1. One-time setup in App Store Connect

1. Check the signing team. Open `app/ios/Runner.xcworkspace` in Xcode, select the **Runner** target > **Signing & Capabilities**. Leave **Automatically manage signing** on and pick your team. If your team differs from the one in the project, Xcode updates `DEVELOPMENT_TEAM`; commit that change.
2. If you need a different bundle identifier (for example, `com.codepup.choreban` is taken), change it in the same screen for all three build configurations, and change the `RunnerTests` ones to match (`<your id>.RunnerTests`).
3. Register the bundle identifier: [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list) > **+** > **App IDs** > **App**, Explicit bundle ID `com.codepup.choreban`. No capabilities are needed. (Xcode may also do this for you the first time it signs.)
4. Create the app record: [App Store Connect](https://appstoreconnect.apple.com) > **Apps** > **+** > **New App**.
   - Platform: iOS
   - Name: Choreban (must be unique on the App Store; add a suffix if it is taken, the Home Screen name stays "Choreban")
   - Primary language: English
   - Bundle ID: `com.codepup.choreban`
   - SKU: anything, e.g. `choreban`
   - User access: Full Access

## 2. Build and upload a build

Each upload needs a build number higher than the last one. Bump the number after `+` in `app/pubspec.yaml` (e.g. `0.1.0+1` to `0.1.0+2`), or pass `--build-number`.

From the repository root:

```sh
cd app
flutter test
flutter build ipa --release        # add --build-number=2 etc. instead of editing pubspec.yaml
```

This signs with your team (automatic signing) and writes the `.ipa` file in `app/build/ios/ipa/` and an archive in `app/build/ios/archive/Runner.xcarchive`.

Upload it with either:

- **Transporter** (free on the Mac App Store): sign in, drag in the `.ipa` file from `app/build/ios/ipa/`, click **Deliver**; or
- **Xcode**: open `app/build/ios/archive/Runner.xcarchive` (it opens in the Organizer), click **Distribute App** > **TestFlight & App Store** (or **App Store Connect** > **Upload**) and follow the prompts.

If `flutter build ipa` fails on signing, open `app/ios/Runner.xcworkspace` in Xcode once, fix what **Signing & Capabilities** reports, then run it again.

After uploading, the build shows in App Store Connect > your app > **TestFlight** as "Processing" for a few minutes to an hour. You get an email when it's ready.

## 3. Invite Members

Two kinds of tester; pick one.

**Internal testers (simplest, up to 100, no review).** They must be users on your App Store Connect team.

1. App Store Connect > **Users and Access** > **+**: add the Member by email with the role **Customer Support** or **Marketing** (any role works; these see the least). They accept the email invite.
2. Your app > **TestFlight** > **Internal Testing** > **+** to create a group (e.g. "Household"), turn on **Automatic Distribution**, and add those users.
3. Every processed build is then offered to the group automatically.

**External testers (anyone with an email address, needs Beta App Review).**

1. Your app > **TestFlight** > **External Testing** > **+** to create a group (e.g. "Household").
2. Add the build to the group. The first build of each version goes to Beta App Review (usually under a day). Fill in **Test Information**: a feedback email, and in **Beta App Review Information** explain that the app connects to a self-hosted server on the tester's home network over HTTP, so a demo server address isn't available; turn off **Sign-in required**.
3. Add testers by email, or turn on a **Public Link** and send it to the Members only (anyone with the link can join).

## 4. What a Member does

1. Install **TestFlight** from the App Store on the iPhone.
2. Open the invite email (or the public link) on the iPhone and tap **Accept** / **View in TestFlight**, then **Install**.
3. Open Choreban. It asks for the server address. Enter the Household's address, e.g. `http://192.168.1.20:8080` on the home Wi-Fi, or the Tailscale address from [deployment.md](./deployment.md#5-reach-it-from-outside-home-with-tailscale). If iOS asks to allow Choreban to find devices on the local network, tap **Allow** (it is needed to reach a home-network address; it can be changed later in Settings > Privacy & Security > Local Network).
4. The Board opens. The address can be changed later with the Settings button.

TestFlight builds expire after 90 days. Upload a new build (step 2) before then; Members get it through TestFlight.

## Checking the iOS build without signing

Anyone can check that the iOS project builds, without an Apple account:

```sh
cd app
flutter build ios --no-codesign
```
