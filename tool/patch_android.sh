#!/usr/bin/env bash
# Adapte le projet Android généré pour l'empreinte digitale (local_auth).
set -e
MAIN=$(find android/app/src/main -name MainActivity.kt | head -1)
sed -i 's/FlutterActivity/FlutterFragmentActivity/g' "$MAIN"
MANIFEST=android/app/src/main/AndroidManifest.xml
grep -q USE_BIOMETRIC "$MANIFEST" || sed -i '0,/<manifest[^>]*>/s//&\n    <uses-permission android:name="android.permission.USE_BIOMETRIC"\/>/' "$MANIFEST"
for f in android/app/build.gradle android/app/build.gradle.kts; do
  [ -f "$f" ] && sed -i 's/minSdk = flutter.minSdkVersion/minSdk = 24/; s/minSdkVersion flutter.minSdkVersion/minSdkVersion 24/' "$f"
done
echo "Android patché"
