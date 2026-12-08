#!/bin/sh
# Turns on R8 (code shrinking and optimization) for release builds in the
# installed Godot Android build template: android/build/build.gradle.
# Godot has no export option for it and reinstalls the template on a clean
# checkout, so run this after the template is installed and before the
# export (build-main.yml does). Safe to run twice.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build=${1:-android/build}
gradle="$build/build.gradle"
test -f "$gradle" || { echo "No $gradle: install the Android build template first." >&2; exit 1; }
cp "$here/proguard-rules.pro" "$build/proguard-rules.pro"
if grep -q "minifyEnabled true" "$gradle"; then
	echo "R8 already on in $gradle"
	exit 0
fi
# The release block of buildTypes (the first "release {" is in signingConfigs).
perl -0pi -e 's/(buildTypes \{.*?\n([ \t]*)release \{\n)/$1$2    minifyEnabled true\n$2    proguardFiles getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro"\n/s' "$gradle"
grep -q "minifyEnabled true" "$gradle" || { echo "Could not turn R8 on in $gradle" >&2; exit 1; }
echo "R8 on in $gradle"
