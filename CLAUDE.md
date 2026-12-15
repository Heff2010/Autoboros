# Retro Keyboard (working title)

An iOS keyboard that brings back the feel of iOS 7-9 typing: it fixes obvious typos and otherwise leaves you alone. No AI and no network.

## Working rules

- Build only the current phase in PLAN.md. Don't add features nobody asked for; suggest them in one line instead.
- The owner has no local Mac. Everything must build and test from the command line through GitHub Actions.
- Keep changes small, one topic per branch. Run the engine tests before every push.
- Write our own code fresh. Never copy leaked or decompiled Apple code, Apple's dictionaries, artwork or sounds. Outside open-source code is allowed only under a permissive license (Apache 2.0, MIT, BSD) and must be credited in `Tools/SOURCES.md`. No GPL code: it doesn't fit the App Store.

## Layout

```
Engine/        Swift package: Android's LatinIME engine (C++, Sources/LatinIME), the Swift rules around it, tests. Foundation only, never UIKit.
Keyboard/      Keyboard extension (UIKit). Draws keys, sends taps to Engine.
App/           Host app (SwiftUI): setup steps, settings, a text box to try the keyboard.
AppUITests/    Simulator UI tests that type on the keyboard.
Tools/         Script that copies the LatinIME engine and dictionary from AOSP.
project.yml    XcodeGen config. Never commit or hand-edit the .xcodeproj.
```

## Commands

```
swift test --package-path Engine      # runs on Linux or Mac (add -c release for the 10 ms speed check)
xcodegen generate                     # Mac only
xcodebuild test -scheme App -destination 'platform=iOS Simulator,name=<installed iPhone>'
gh run watch                          # follow CI
gh run view --log-failed              # read a CI failure
```

## CI

- Engine tests: Linux runner with a Swift container, on every push.
- App build and simulator tests: `runs-on: xcode-27`, only when `App/`, `Keyboard/`, `Engine/` or `project.yml` changes.
- Cancel older runs on the same branch. Mac minutes cost about ten times Linux minutes on private repos.
- Test builds: manual workflow `ipa.yml` builds an unsigned IPA as a download. The owner signs and installs it on the iPhone with Feather, using a wildcard development profile. CI holds no signing keys for this.
- TestFlight upload (Phase 5 beta and release only): manual trigger. Signing uses an App Store Connect API key held in GitHub Secrets. Never print or commit keys.

## Correction engine

We use Android's classic keyboard engine, AOSP LatinIME's native suggestion code (Apache 2.0), not one of our own. It is the pre-machine-learning engine: key proximity, edit distance and word frequency over a dictionary trie. It lives unchanged in `Engine/Sources/LatinIME/src`, pinned to an AOSP release by `Tools/vendor_latinime.sh`. Don't edit those files; change behavior in our Swift code or the C interface beside them.

**Coordinates.** Taps keep x in key widths and y in row heights (row starts: top 0, middle 0.5, bottom 1.5). `Corrector` scales them to the engine's units: a key is 100 wide and a row 140 tall. Keep the real touch point for every letter, not just the letter.

**When to auto-correct** follows LatinIME's Java code (`Suggest.java`), ported to `Autocorrector.swift`:

- Take the engine's top suggestion. A whitelisted shortcut ("im" to "I'm", "cant" to "can't") always wins.
- Otherwise correct only if the typed word is not a dictionary word, is longer than one letter, and the suggestion's normalized score reaches the threshold: 0.185, Android's default "Modest" setting.
- Never correct words with digits or with two or more capitals.

**Behavior**

1. Correct only when the user types a space or punctuation.
2. Never change a typed word that is in the dictionary, except for Android's shortcuts (cant, wont). Leave its, were, well, ill and id alone: Android would change ill and id, so we skip those two shortcuts.
3. If no suggestion reaches the threshold, leave the text alone.
4. Backspace right after a correction restores what was typed. Remember that rejection and don't repeat it.
5. Keep the user's capitalization.
6. Changing earlier words is OFF. iOS 7 appears to have had this, so keep it possible behind a setting.
7. No row of three word suggestions. That arrived in iOS 8.

**Dictionary**

- Android's English dictionary, `main_en.dict` from the same AOSP release, plus a small hand-kept list of words never to correct (lol, ok, wifi, app).
- Never treat a web frequency list as the list of valid words: those lists contain "teh", "recieve" and "definately", which would stop them being corrected.
- Record the license of every code and data source in `Tools/SOURCES.md`.
- Ship as one read-only binary file, memory-mapped.

**Tests that must always pass** (taps at key centers)

```
teh>the  thr>the  adn>and  becuase>because  tomorow>tomorrow
definately>definitely  recieve>receive  woukd>would  thsnks>thanks
keybosrd>keyboard  dont>don't  didnt>didn't  taht>that  wiht>with
freind>friend  seperate>separate  yiu>you  hwllo>hello  occured>occurred
untill>until  grest>great  peopel>people  ahve>have  whst>what
xqzt>(unchanged)  lol>(unchanged)
```

Known difference: Android turns helo into help, not hello. `TypoListTests.androidDifferences` checks it so any change is noticed.

Also keep a simulated sloppy-typing test with a fixed random seed. A change to the engine or its settings must not lower its score.

## Keyboard extension limits

- `RequestsOpenAccess` stays false. The keyboard can read the app's shared container but not write to it, so the app writes settings and the keyboard stores rejections in its own container.
- Stay under 30 MB of memory. Developers report iOS stopping keyboards somewhere around 30-60 MB.
- Nothing can be drawn outside the keyboard's own area. That rules out iOS 7's correction bubble beside the word and top-row key pop-ups that stick out above. Use a slim strip above the keys for both: it shows the pending correction (tap to reject) and gives pop-ups room.
- iOS uses its own keyboard for password and phone number fields. There is no microphone access.
- Return quickly from every touch. Run corrections off the main thread and drop stale results.

## App Store rules that affect the design

- Include a key that switches to the next keyboard.
- Work fully without Full Access and without a network.
- Don't give keys surprising jobs, and don't open apps other than Settings.
- Don't look confusingly similar to Apple's interface, and don't include Apple emoji (5.2.5). Go for flat and retro-inspired, with our own colors, spacing and icons.
- From April 2027, uploads need the iOS 27 SDK (Xcode 27) and must target iOS 15 or later.
