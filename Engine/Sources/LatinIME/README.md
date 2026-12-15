# LatinIME correction engine

Android's keyboard correction engine, from the Android Open Source Project
(AOSP). This is the classic engine Android shipped from about 2012 on: it
matches the keys you touched against a dictionary using key distances, edit
distance and word frequency. There is no machine learning in it.

- `src/` and `NOTICE`: copied unchanged from AOSP LatinIME `native/jni/src`,
  release android-16.0.0_r4 (commit `efb2760302cb8824ae9fe36f993c48d5adc818b2`).
  Licensed under the Apache License 2.0; see `NOTICE`. Don't edit these files.
  Refresh them with `sh Tools/vendor_latinime.sh`.
- `include/latinime_c.h`, `latinime_c.cpp`: a small C interface so Swift can
  call the engine. It does what LatinIME's Java code did on Android: builds
  the key proximity grid and reads back the suggestions.
- `shim/jni.h`: the engine was written to be called from Java. This stand-in
  gives it the Java types it expects, backed by plain arrays, so it builds
  without Java.

The auto-correction decision (when to replace a word) was in LatinIME's Java
code. It is ported to Swift in `Engine/Sources/Engine/Autocorrector.swift`.
