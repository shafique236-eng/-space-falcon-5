# Firebase Phone Auth for Space Falcon 5

Godot 4.3 Android plugin v2 integration scaffold.

## Build the Android library

From android/firebase_auth_plugin, use JDK 17 and Android SDK 34:

    gradle :plugin:assembleDebug :plugin:assembleRelease

Copy the generated AAR files to:

- addons/firebase_phone_auth/bin/debug/FirebasePhoneAuth-debug.aar
- addons/firebase_phone_auth/bin/release/FirebasePhoneAuth-release.aar

AAR build outputs are intentionally not committed yet.

## Firebase configuration

The Android application must initialize Firebase from android/app/google-services.json.
The file must match package com.spacefalcon5.game. Enable Phone in Firebase Console >
Authentication > Sign-in method, configure SMS regions, and add SHA-1 and SHA-256
fingerprints for the signing certificate. Firebase test phone numbers can be used
before enabling real SMS delivery.

## Godot setup

1. Install the Godot Android build template.
2. Enable this addon in Project > Project Settings > Plugins.
3. Enable Gradle Build in the Android export preset.
4. Build the AAR files and place them in the paths above.
5. Export a debug APK and test on a physical Android device.

The native bridge emits phone_otp_sent, phone_auth_success, phone_auth_failed,
and phone_otp_auto_verified. Connect these signals from GDScript and forward
successful UID, ID token, and refresh token to
AuthManager.complete_phone_otp_sign_in().

This scaffold is not yet a verified production integration. Firebase Console
provider configuration, Android app Gradle configuration, signing fingerprints,
and real-device SMS tests remain required.
