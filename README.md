# Multi-language Logo Quiz

Flutter quiz with animal images and a Kotlin Android entry point.

## Run on Android

Use Flutter 3.7.7, JDK 17, and Android SDK Platform 36. Flutter supplies the
Gradle wrapper scripts during the first build.

```sh
flutter pub get
flutter devices
flutter run -d <android-device-id>
```

The Android build uses Kotlin 2.5.0, Android Gradle Plugin 8.13.2, and
Gradle 8.14.4.

### Build a smaller APK

```sh
flutter build apk --release --split-per-abi
```

Choose the APK for your device from `build/app/outputs/flutter-apk/`.
Most current phones use `app-arm64-v8a-release.apk`. These local builds use
the debug signing key defined in the project.

## Check the project

```sh
flutter analyze
flutter test
```

## Run in a browser

```sh
flutter pub get
flutter run -d chrome --web-renderer html
```

Little Lingo has two worlds, animals and fruit, with five levels and six words
per level. Each word combines listening, picture selection, and spelling.
Pronunciation clips are bundled, and completing a level unlocks the next one.
The album and earned progress are saved on the current device or browser.
