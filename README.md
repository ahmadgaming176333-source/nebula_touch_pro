# Nebula Touch Pro God Edition

A Flutter (Android and iOS) touch-response trainer with sensitivity profiles, a
crosshair and HUD studio, an avatar prompt builder and local session analytics.

## Setup

Needs Flutter 3.50.4 (Dart 3.14.4) or a compatible newer release.

1. Unzip this project somewhere safe, for example `~/nebula_source`.
2. Create the platform folders in a new, separate location:

   ```bash
   flutter create --platforms=android,ios --org com.yourcompany nebula_touch_pro
   ```

3. Copy `lib/`, `test/`, `pubspec.yaml`, `analysis_options.yaml` and
   `README.md` from the unzipped folder over the new project.
4. Delete the generated `test/widget_test.dart`.

## Commands

Run these from the project root.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
flutter build appbundle --release
flutter build ipa --release    # macOS with Xcode and Apple signing only
```

## Android release signing

A new project signs release builds with the debug key, which Google Play
rejects. Create an upload key and keep it out of version control:

```bash
keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Create `android/key.properties`:

```properties
storePassword=YOUR_PASSWORD
keyPassword=YOUR_PASSWORD
keyAlias=upload
storeFile=/absolute/path/upload-keystore.jks
```

In `android/app/build.gradle.kts`, add at the top:

```kotlin
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystoreFile = rootProject.file("key.properties")
if (keystoreFile.exists()) {
    keystoreProperties.load(FileInputStream(keystoreFile))
}
```

Inside `android { }`, add the signing config and point the release build at it,
replacing the generated debug `signingConfig` line:

```kotlin
signingConfigs {
    create("release") {
        keyAlias = keystoreProperties["keyAlias"] as String?
        keyPassword = keystoreProperties["keyPassword"] as String?
        storeFile = keystoreProperties["storeFile"]?.let { file(it) }
        storePassword = keystoreProperties["storePassword"] as String?
    }
}
buildTypes {
    release {
        signingConfig = signingConfigs.getByName("release")
    }
}
```

## Before shipping

- Set the display name in `android/app/src/main/AndroidManifest.xml`
  (`android:label`) and `ios/Runner/Info.plist` (`CFBundleDisplayName`).
- For 120 Hz on ProMotion iPhones, check that `Info.plist` has
  `CADisableMinimumFrameDurationOnPhone` set to true.
- Test multi-finger drills, haptics, frame rate and clipboard import on real
  devices. System gestures can interrupt three- and four-finger input.

## Layout

```text
lib/
  core/      telemetry math, theme, haptics
  domain/    profiles, HUD model, drill engine, prompt builder (pure Dart)
  data/      storage adapters, backup format, repository
  features/  canvas, sensi, hud, avatar, profiles
test/        telemetry, serialization and drill engine tests
```

## Behaviour and limits

- Sensitivity and DPI values are saved notes. The app does not read or change
  game memory, OS settings or other apps, and draws no overlays.
- Haptic strength in drills follows the first favorite profile (default 60%).
- History keeps the latest 100 sessions. Undo covers the last 20 changes and
  is cleared when the app closes.
- Data stays on the device unless you copy an export. Copied text can be read
  by whatever you paste it into.
- To use another backend, implement `StorageAdapter` and pass it to
  `AppRepository` in `lib/main.dart`.
