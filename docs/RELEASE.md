# Releasing MUKLadder on Google Play

Steps that need the project owner. Nothing here may put a password, key or
keystore into Git.

## 1. Choose the permanent app ID

The app is still `com.example.mukladder`. Google Play rejects
`com.example.*`, and the ID can never change after the first upload.

When the ID is chosen (for example `ug.ac.mak.mukladder`):

1. In Firebase Console → Project settings → *Your apps*, add an Android app
   with the new package name, then download its `google-services.json`.
2. Replace `android/app/google-services.json` with it. (It holds the app's
   public Firebase config; access is protected by the security rules and,
   later, App Check.)
3. Update `namespace` and `applicationId` in `android/app/build.gradle.kts`
   and move `MainActivity.kt` to the matching Kotlin package folder.
4. Re-run `flutterfire configure` (or update `lib/firebase_options.dart`)
   so the Android app ID matches the new registration.
5. Build and smoke-test before deleting the old Firebase Android app.

## 2. Create the upload key (once)

Run on your own computer, choosing your own passwords when asked:

```bash
keytool -genkey -v -keystore ~/keys/mukladder-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then copy `android/key.properties.example` to `android/key.properties`
(git-ignored) and fill in the passwords and the keystore path. Keep a backup
of the `.jks` file and passwords somewhere safe outside the repository.
With Play App Signing, Google holds the final signing key and this upload
key can be reset if lost.

## 3. Build the release bundle

```bash
flutter build appbundle --release
```

Without `android/key.properties` the build warns and signs with the debug
key; such a bundle cannot be uploaded.

## 4. App Check

After the app ID change, register the app for App Check (Play Integrity)
in Firebase Console, then set `ENFORCE_APP_CHECK=true` in `functions/.env`
(copy `functions/.env.example`), redeploy functions, and turn on
enforcement for Firestore and Storage.

## 5. Play Console listing

- **Account deletion:** in-app under Profile → *Delete account*
  (`deleteMyAccount`). Play also asks for a web link where users can
  request deletion without the app; until one exists, give an email
  address for deletion requests.
- **Data safety form:** the app stores name, email, optional profile photo,
  payment reference (text only, no card or mobile-money credentials),
  match results and device push tokens. Data is encrypted in transit
  (HTTPS) and can be deleted by the user.
- **Privacy policy:** required; not yet written.
