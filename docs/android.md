# Installing Choreban on Android

Members with Android phones install the Choreban app straight from an APK file, without Google Play. You build the APK once on a computer, sign it with your own key, and copy it to each phone.

The app talks to the Household's server over plain HTTP, on the home network or over Tailscale (see [deployment.md](./deployment.md)). The app's Android settings already allow this: it has the `INTERNET` permission and `usesCleartextTraffic` turned on. You don't need to change anything for it.

| | |
| --- | --- |
| App name on the phone | Choreban |
| Application id | `com.codepup.choreban` |
| Version | from `version:` in `app/pubspec.yaml` |

## What you need

- The Choreban repository and [Flutter](https://docs.flutter.dev/get-started/install) on a Mac, Linux or Windows computer.
- The Android SDK and a Java runtime. Installing [Android Studio](https://developer.android.com/studio) gives you both. Run `flutter doctor` and fix anything it reports under "Android toolchain".
- `keytool`, which comes with Java. If `keytool` isn't found, use the one inside Android Studio:
  - macOS: `/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool`
  - Linux: `<android-studio>/jbr/bin/keytool`
  - Windows: `C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe`

## 1. Create your signing key (once)

Android only installs signed apps, and it only installs an **update** if it is signed with the **same key** as the version already on the phone. Make one key, keep it, and back it up. If you lose it, Members must uninstall the app (which also clears the saved server address) before they can install a new version.

Create the keystore somewhere **outside** the repository, for example in your home folder:

```sh
keytool -genkeypair -v \
  -keystore ~/choreban-upload.jks \
  -storetype PKCS12 \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

`keytool` asks for a password and for your name and organisation (anything is fine; nobody sees them). With a PKCS12 keystore the key password is the same as the keystore password.

Keep `choreban-upload.jks` and its password somewhere safe, such as a password manager. **Never commit the keystore or its password.**

## 2. Tell the build where the key is (once)

Create the file `app/android/key.properties` with this content, using your own password and path:

```properties
storePassword=<the password you chose>
keyPassword=<the same password>
keyAlias=upload
storeFile=/Users/you/choreban-upload.jks
```

- `storeFile` must be an absolute path (on Windows, use forward slashes or `\\`, for example `C:/Users/you/choreban-upload.jks`).
- `key.properties`, `*.jks` and `*.keystore` are already git-ignored. Check with `git status` that `key.properties` does not show up before you commit anything.

If `key.properties` is missing, release builds are signed with Flutter's debug key instead. That APK installs and works, but it is only for trying things out: a later APK signed with your own key can't update it.

## 3. Build the APK

From the repository root:

```sh
cd app
flutter build apk --release
```

The APK is written to `app/build/app/outputs/flutter-apk/app-release.apk`. It works on all common phones (arm64, 32-bit ARM and x86_64).

To check that it is signed with your key (optional):

```sh
"$ANDROID_HOME"/build-tools/<version>/apksigner verify --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
```

The "certificate DN" it prints should be the name you gave `keytool`, not `CN=Android Debug`.

When you release a new version, raise `version:` in `app/pubspec.yaml` (for example `0.1.0+1` to `0.2.0+2`; the number after `+` must go up), then build again with the same key.

## 4. Install it on a phone

Pick one of these.

**With a USB cable (adb).** On the phone, turn on Developer options (Settings > About phone > tap "Build number" seven times), then turn on USB debugging (Settings > System > Developer options). Connect the phone, accept the prompt on it, then:

```sh
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

`-r` updates the app if it is already installed and keeps its saved server address. `adb` is in the Android SDK's `platform-tools` folder.

**Without a cable.** Copy `app-release.apk` to the phone (a shared drive, a USB stick, a message to yourself, or a file on the home server). Open it on the phone with the Files app. Android asks you to allow the app you opened it from to "install unknown apps"; allow it, then tap **Install**. Google Play Protect may warn that it doesn't recognise the app; choose **Install anyway**. You can turn "install unknown apps" off again afterwards.

## 5. Connect to the Household

1. Open **Choreban** on the phone. On first launch it asks for the server address.
2. Enter the address of the Household's server, for example `http://192.168.1.20:8080` on the home Wi-Fi, or `http://<machine-name>:8080` over Tailscale ([deployment.md, steps 4 and 5](./deployment.md#4-reach-it-on-the-home-network)). If you leave out `http://`, the app adds it.
3. The app checks it can reach the server, saves the address and opens the Board.

To change the address later, tap the Settings button on the Board.

If it says "Couldn't reach a Choreban server at that address":

- Check the phone is on the home Wi-Fi (or connected to Tailscale), not on mobile data.
- Open the same address in the phone's browser. If the browser can't load it either, the problem is the network or the server, not the app.
- Check the port (`:8080` by default) and that the home machine's firewall allows it.
