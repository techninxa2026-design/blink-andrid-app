# Blink Android Firebase setup

Register an Android app in Firebase Console with the exact existing package:
`com.techinxa.blink_android`.

The Firebase Android app registration must match that package. Do not modify the application ID or manually rewrite another app's JSON.

Download the generated `google-services.json` and place it in `android/app/google-services.json`. The Google Services Gradle plugin activates automatically when this file is present. Without it the existing app can still build and run, but Firebase will not initialize.

All Android Gradle scripts use Groovy DSL (.gradle), and native MainActivity remains Java. Use JDK 17, Flutter 3.50.1 (CI baseline), Android Gradle Plugin 9.1.1, Gradle wrapper 9.3.1 and Android SDK 36. Kotlin 2.4.10 is retained for Flutter plugins that still need it. Do not keep duplicate .gradle.kts scripts or run flutter create over the project.

The Gradle plugin is 4.6.0, the Android Firebase BoM is 35.2.0, and the FlutterFire packages are pinned to the matching releases. Firebase Core initializes on Android startup. Analytics SDK is included. Firebase Messaging SDK is installed, with automatic token generation disabled until authenticated device registration and server-side delivery are implemented.

Run from blink_android:
```
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

For a configured build, verify the Google Services task in android:
```
.\gradlew.bat :app:processDebugGoogleServices
```

Never commit a Firebase Admin service account private key. A matching client configuration can be committed to the app repository if intended by the project owner. Firebase does not replace the current NestJS API, MariaDB, or in-app notifications.

## Google login
Google Sign-In uses the existing Web OAuth client as the server client ID. The Blink API exchanges the Google ID token through Firebase Authentication and returns Blink's JWT session. New accounts complete phone and terms; existing accounts confirm their password before linking. Run flutter pub get to refresh the lockfile before release. Use the exact Blink google-services.json for the registered Android package, and build using a registered signing certificate.
