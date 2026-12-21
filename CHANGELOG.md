# Changelog

## 0.4.0

- **Keep files in the app:** `saveToApp(file, {folder, fileName})` copies a picked, captured or downloaded file into the app's private storage (Android `filesDir`, iOS Application Support), which the OS never clears, unlike the cache every other call returns files in. It returns a `SavedFile` with a relative `path`; store that, and get a fresh `file://` URI with `savedFileUri(path)`, because the iOS app folder moves on every app update. `deleteSavedFile(path)` and `clearSavedFiles(folder?)` remove them. None of them reject.

## 0.2.0

- **Expo config plugin:** add `"react-native-document-kit"` to `plugins` in `app.json`. It adds the iOS camera and microphone permission texts (`cameraPermission`, `microphonePermission`) and raises Android `minSdkVersion` to 29, and `compileSdkVersion` to 36 where Expo's default is lower. `"microphonePermission": false` leaves the microphone out: no iOS text, and `RECORD_AUDIO` is removed on Android. Works in development builds (`expo prebuild`, EAS Build), not in Expo Go. Replaces the `expo-build-properties` setup from the README.
- **Expo test app:** `expo-example/` shows the plugin setup and has a button for every feature.
- **Install the demo on your phone:** each GitHub Release now has an installable Android APK of the Playground, built by a GitHub Action. The README and docs site link to it, with a QR code.
- **Playground:** each feature shows its own last call and result in its section, instead of one shared panel at the top.
- **iOS:** the photo library picker no longer reports a failure when it opens slowly. On iOS 26 its screen can take a second or more to appear; DocumentKit now waits up to 10 seconds before treating a screen as refused, and checks up front that the current screen can present one.

## 0.1.1

Docs only, no code changes.

- **Shorter README:** the npm page is now a short overview. The full guide moved to [`docs/GUIDE.md`](https://github.com/PremRockz/react-native-document-kit/blob/main/docs/GUIDE.md).
- **Live demo:** the README links to the Playground app running in the browser ([try it](https://appetize.io/app/b_grlhwnmqijfqcq4kxve2kg3n6i)).
- **README:** screenshots, npm badges, an Expo section, a fuller iOS status note and a contributing section. The npm homepage is now the documentation site.
- **Playground:** a demo app in `example/` with every option as a switch, showing the call it made and what it returned. Its video and text samples point to working URLs.

## 0.1.0

First release. Android is ready; iOS is experimental (complete and compiling, not yet run on a device).

- **In-app camera:** photo and video
  - flash and torch, zoom, front/back
  - multiple captures (`allowMultiple`)
  - a review screen with a Crop & Rotate editor: crop with shape presets, straighten, rotate, flip
- **System camera:** photo and video.
- **Photo library and document picker:** single or multiple selection. The library can reuse the camera's review screen.
- **Downloads:** caching, retries, resume, `forceRefresh` and Android notifications. Saving to the device.
- **In-app preview:** PDF, images, text, CSV and HTML, plus DocumentKit's own video and audio player (speed, skip, mute, full screen, download).
- **Expired sessions:** a 401/403 calls `onUnauthorized`, which can supply fresh headers for one retry.
- **Customisation:** every colour, the font and every text (`theme`, `labels`).
