# Action plan

Finish each phase before starting the next. The correction engine comes first because it is the whole point of the app, and it can be tested without a Mac or an iPhone.

## Phase 0: Setup

- [ ] Create the GitHub repo. Public repos get standard Mac runners free; private ones pay about $0.062 a minute after the plan's included credit.
- [ ] Add CLAUDE.md and PLAN.md.
- [ ] Add the folder layout, `project.yml` and two CI jobs: engine tests on Linux, app build on `xcode-27`.

**Done when:** an empty app and keyboard build on GitHub's Mac with no errors.

## Phase 1: Correction engine

- [ ] Build the dictionary file from a curated word list plus frequencies.
- [ ] Write the weighted Wagner-Fischer search over the trie.
- [ ] Add the behavior rules: leave real words alone, undo, remember rejections.
- [ ] Add the typo list and the simulated sloppy-typing test.
- [ ] Replace our own search and dictionary with Android's classic LatinIME engine and its English dictionary. Our engine didn't feel like the old keyboards on the phone; Android's is a proven one from the same era. Keep our behavior rules, the typo list and the sloppy-typing test.

**Done when:** every typo in CLAUDE.md passes and a correction takes under 10 ms. Words of 15 letters or more may take up to 30 ms on CI, because Android's engine is slower on them; searches run off the main thread.

## Phase 2: Plain keyboard

- [ ] Letters, shift, caps lock, backspace with repeat, space, return, numbers and symbols, next-keyboard key.
- [ ] Automatic capitals and double-space for a period.
- [ ] Make shift's on and off states obvious. This was iOS 7's best-known flaw.
- [ ] Send real touch points to the engine.

**Done when:** you can type a full message in the simulator with corrections working.

## Phase 3: On your iPhone

Test builds go on the phone with Feather, the on-device IPA signer, instead of TestFlight. CI builds an unsigned IPA and Feather signs it with your own developer certificate.

- [x] Join the Apple Developer Program.
- [ ] Add a manual CI workflow that builds an unsigned IPA (app with the keyboard inside) as a download.
- [ ] In the Apple Developer site: register the iPhone's UDID, make an Apple Development certificate (export it as .p12), a wildcard App ID `com.heff2010.*`, and a development profile for that App ID that includes the iPhone.
- [ ] Import the .p12 and profile into Feather. Turn on Developer Mode on the iPhone.
- [ ] Install a build through Feather, turn the keyboard on in Settings, and check it types.
- [ ] Use it as your main keyboard for a week and write down every bad correction.

**Why a wildcard profile:** Feather signs the app and the keyboard inside it with the one profile you give it. A wildcard App ID covers both `com.heff2010.autoboros` and `com.heff2010.autoboros.keyboard`. Keep Feather's "change bundle ID" option off.

**Known limit:** a wildcard App ID can't carry App Groups. Until the app needs a shared container (app writes settings, keyboard reads them), that doesn't matter. When it does, switch to a CI-signed Ad Hoc IPA with two explicit profiles, kept in GitHub Secrets.

**Done when:** you prefer it to Apple's keyboard. If you don't, fix the engine before going further.

## Phase 4: Look and feel

- [ ] Flat, retro-inspired theme in light and dark.
- [ ] Key pop-ups and the correction strip above the keys.
- [ ] Setup screens that explain how to turn the keyboard on.

**Done when:** it looks finished and is clearly not Apple's own design.

## Phase 5: Release

- [ ] Beta with 10 to 20 people.
- [ ] Check data licenses, and ask a lawyer about Apple's keyboard patents (start with US 7,957,955).
- [ ] Add the App Store Connect API key to GitHub Secrets and a manual TestFlight upload. TestFlight is for the beta and release only; personal testing stays on Feather.
- [ ] Privacy policy, screenshots and App Store submission, built with Xcode 27.

## Not in version 1

Swipe typing, emoji, themes, other languages, iPad layout, word suggestions, dictation.

## Open decisions

| Decision | Assumed for now |
|---|---|
| Change earlier words, as iOS 7 seems to have done? | Off |
| Suggestion row from iOS 8-9? | No |
| Public or private repo? | Public, for free Mac time |
| Name | Retro Keyboard (placeholder) |
