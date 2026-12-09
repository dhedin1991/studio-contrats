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
# Force compileSdk 36 pour les plugins (file_picker compile en 34)
if [ -f android/build.gradle.kts ]; then
cat >> android/build.gradle.kts <<'KTS'

subprojects {
    val forceSdk = {
        extensions.findByName("android")?.let { ext ->
            (ext as com.android.build.gradle.BaseExtension).compileSdkVersion(36)
        }
    }
    if (state.executed) forceSdk() else afterEvaluate { forceSdk() }
}
KTS
elif [ -f android/build.gradle ]; then
cat >> android/build.gradle <<'GRV'

subprojects {
    if (state.executed) { if (hasProperty('android')) android.compileSdkVersion 36 } else { afterEvaluate { p -> if (p.hasProperty('android')) { p.android.compileSdkVersion 36 } } }
}
GRV
fi
echo "compileSdk 36 forcé"
