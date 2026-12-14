#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
APP_NAME="${APP_NAME:-تطبيقي}"; SITE_URL="${SITE_URL:-https://raseel.pages.dev}"
PKG="com.raseel.app$(echo -n "$SITE_URL$APP_NAME" | md5sum | cut -c1-8)"
sed -i "s|__SITE_URL__|$SITE_URL|g" app/src/main/java/com/raseel/builder/MainActivity.java
sed -i "s|__PACKAGE__|$PKG|g; s|__APP_NAME__|$APP_NAME|g" app/src/main/AndroidManifest.xml
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/android-sdk}}"
BT="$(ls -d "$SDK"/build-tools/*/ | sort -V | tail -1)"; BT="${BT%/}"
AJAR="$(ls "$SDK"/platforms/android-*/android.jar | sort -V | tail -1)"
WORK="$PWD/build/work"; rm -rf "$WORK"; mkdir -p "$WORK/classes" "$WORK/dex" "$WORK/assets"
"$BT/aapt2" compile --dir app/src/main/res -o "$WORK/compiled.zip"
"$BT/aapt2" link -o "$WORK/unsigned.apk" -I "$AJAR" --manifest app/src/main/AndroidManifest.xml \
  -A "$WORK/assets" --min-sdk-version 24 --target-sdk-version 35 "$WORK/compiled.zip"
javac -encoding UTF-8 -source 8 -target 8 -bootclasspath "$AJAR" -d "$WORK/classes" \
  $(find app/src/main/java -name '*.java')
jar --create --file "$WORK/classes.jar" -C "$WORK/classes" .
"$BT/d8" --min-api 24 --output "$WORK/dex" "$WORK/classes.jar"
(cd "$WORK/dex" && "$BT/aapt" add ../unsigned.apk classes.dex >/dev/null)
"$BT/zipalign" -f 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"
if [ -n "${KEYSTORE_B64:-}" ]; then echo "$KEYSTORE_B64" | base64 -d > "$WORK/ks.jks";
else keytool -genkeypair -keystore "$WORK/ks.jks" -alias raseel -keyalg RSA -keysize 2048 \
  -validity 10000 -storepass raseel123 -keypass raseel123 -dname "CN=Raseel" >/dev/null 2>&1; fi
OUT="$PWD/app.apk"
"$BT/apksigner" sign --ks "$WORK/ks.jks" --ks-pass pass:raseel123 --key-pass pass:raseel123 \
  --out "$OUT" "$WORK/aligned.apk"
"$BT/apksigner" verify "$OUT"; ls -la "$OUT"
