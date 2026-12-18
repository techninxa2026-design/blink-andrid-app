# Blink Android release

The maintained app is `blink_android`, package `com.techinxa.blink_android`.
The launcher and adaptive icons are cropped from the official web wordmark.
The existing in-app wordmark is unchanged.

## Signing (one-time, private)
Use a permanent release keystore; if one already exists, reuse it. Never
commit the file, put it in build artifacts, or send it/passwords in chat.
For the first release, generate a PKCS12 RSA key with Java keytool on a trusted
machine. Keep two encrypted backups separately from the machine. Loss of the
key prevents signing updates compatible with the installed app.

Configure the Android repository's Actions secrets:
- BLINK_ANDROID_KEYSTORE_BASE64: base64 of the permanent keystore
- BLINK_ANDROID_STORE_PASSWORD and BLINK_ANDROID_KEY_PASSWORD
- BLINK_ANDROID_KEY_ALIAS
- BLINK_ANDROID_CERT_SHA256: SHA-256 of the public signing certificate (hex)

Use the same release key each time. Existing debug builds cannot be updated in
place using the production key; back up any local data and uninstall only if
needed. APK version/build numbers in pubspec.yaml must increase on updates.

## Release procedure
1. Run **Blink signed Android release** in Actions on main. The workflow runs
   analysis, tests, a signed release build and APK certificate/package checks.
2. Download the signed universal APK from the run artifact or draft release.
   On physical Android devices test installation/upgrade, registration, login,
   password recovery, loading feed, camera/gallery upload, messaging, notifications
   (where implemented), calls, theme, logout, and offline/reconnect behavior.
   Use test accounts; keep personal data out of logs.
3. Publish the draft on GitHub only after the physical-device checks pass.
   It contains `blink-android.apk`, its SHA-256 and version/size/source metadata.
   Do not publish CI debug or ephemeral-signed smoke-test artifacts.
4. On the web host, stage the published APK with the Blink web deployment helper;
   it will be offered at the official website's download page after deployment.

Native Google login is not integrated by this workflow; Firebase project
configuration alone does not provide sign-in. Production web Google login
continues to work independently. Background FCM is not enabled until its
authenticated delivery is implemented. Register this permanent key's SHA-1 and
SHA-256 in the matching Firebase/Google Android app before enabling native OAuth.

## Local build
Set BLINK_ANDROID_KEYSTORE_PATH, BLINK_ANDROID_STORE_PASSWORD,
BLINK_ANDROID_KEY_PASSWORD and BLINK_ANDROID_KEY_ALIAS privately in the shell
environment. From blink_android:

    flutter pub get --enforce-lockfile
    flutter analyze --no-fatal-infos
    flutter test
    flutter build apk --release --dart-define=BLINK_API_URL=https://api.techninxa.com
    bash scripts/verify-release-apk.sh build/app/outputs/flutter-apk/app-release.apk EXPECTED_CERT_SHA256

Clear the sensitive environment after building. No debug signing fallback
exists for release tasks.
