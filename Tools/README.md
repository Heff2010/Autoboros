# Tools

## Update Android's correction engine and dictionary

```
sh Tools/vendor_latinime.sh
swift test --package-path Engine
```

This fetches a pinned AOSP release of LatinIME, copies its native engine into `Engine/Sources/LatinIME/src` and its English dictionary to `Engine/Sources/Engine/Resources/main_en.dict`, and checks the dictionary's SHA-256. With the same pin it makes no changes. To move to a newer release, change `COMMIT` and `DICT_SHA256` in the script.

Record every outside source's license in `SOURCES.md`.
