# Sources

Every outside code and data source the app uses, with its license. Add a row before using a new source.

| Source | Version | Used for | License |
|---|---|---|---|
| [AOSP LatinIME](https://android.googlesource.com/platform/packages/inputmethods/LatinIME) native engine (`native/jni/src`) | android-16.0.0_r4, commit `efb2760` | The correction engine, in `Engine/Sources/LatinIME/src` | Apache License 2.0. Copyright The Android Open Source Project. Full text: `Engine/Sources/LatinIME/NOTICE`. |
| AOSP LatinIME English dictionary (`java/res/raw/main_en.dict`, built from `dictionaries/en_wordlist.combined.gz`) | Same commit. Dictionary version 54, dated 2014-10-31 | The list of valid words, their frequencies and shortcuts such as "im" to "I'm" | Ships in the Apache 2.0 LatinIME repository with no separate license. The word list's own origin isn't documented. |
| Hand-kept words in `Lexicon.handKeptWords` (lol, ok, wifi, app) | in this repo | Words never to correct | Ours |

## What this means for the app

- **LatinIME:** Apache 2.0 lets us use and change the code in a paid app. Keep `NOTICE` with the source and show the Apache 2.0 notice in the app's acknowledgements. Say that we changed nothing in `src/` and added our own interface files.
- **Dictionary:** it is distributed as part of the Apache 2.0 repository, so the same terms are the reasonable reading. Because it has no license of its own, check it in the Phase 5 license review.
- **Don't use HeliBoard, OpenBoard or other LatinIME forks.** They are GPL 3.0, which doesn't fit App Store distribution.
