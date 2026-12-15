#!/bin/sh
# Copies Android's LatinIME correction engine and English dictionary into
# Engine/, from a pinned AOSP release. Run from the repository root:
#
#     sh Tools/vendor_latinime.sh
#
# The copy is unchanged. Our own files (shim/, include/, latinime_c.cpp,
# README.md) are left alone. Rerunning with the same pin gives no diff.
set -eu

# AOSP android-16.0.0_r4. The canonical source is
# https://android.googlesource.com/platform/packages/inputmethods/LatinIME;
# this GitHub mirror serves the same commits.
REPO=https://github.com/msft-mirror-aosp/platform.packages.inputmethods.LatinIME.git
COMMIT=efb2760302cb8824ae9fe36f993c48d5adc818b2
DICT_SHA256=581e0a428fff00d4ac574866596d6de9408bb76d1ce9626e34c887113713253f

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$work" init -q
git -C "$work" fetch -q --depth 1 "$REPO" "$COMMIT"
git -C "$work" checkout -q FETCH_HEAD

dest=Engine/Sources/LatinIME
rm -rf "$dest/src"
cp -R "$work/native/jni/src" "$dest/src"
cp "$work/NOTICE" "$dest/NOTICE"
cp "$work/java/res/raw/main_en.dict" Engine/Sources/Engine/Resources/main_en.dict

echo "$DICT_SHA256  Engine/Sources/Engine/Resources/main_en.dict" | sha256sum -c -
echo "Copied LatinIME $COMMIT"
