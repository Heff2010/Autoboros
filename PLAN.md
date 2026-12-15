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

**Done when:** every typo in CLAUDE.md passes and a correction takes under 10 ms.

## Phase 2: Plain keyboard

- [ ] Letters, shift, caps lock, backspace with repeat, space, return, numbers and symbols, next-keyboard key.
- [ ] Automatic capitals and double-space for a period.
- [ ] Make shift's on and off states obvious. This was iOS 7's best-known flaw.
- [ ] Send real touch points to the engine.

**Done when:** you can type a full message in the simulator with corrections working.

## Phase 3: On your iPhone

- [ ] Join the Apple Developer Program ($99 a year). TestFlight needs it.
- [ ] Add the App Store Connect API key to GitHub Secrets.
- [ ] Set up the manual TestFlight upload.
- [ ] Use it as your main keyboard for a week and write down every bad correction.

**Done when:** you prefer it to Apple's keyboard. If you don't, fix the engine before going further.

## Phase 4: Look and feel

- [ ] Flat, retro-inspired theme in light and dark.
- [ ] Key pop-ups and the correction strip above the keys.
- [ ] Setup screens that explain how to turn the keyboard on.

**Done when:** it looks finished and is clearly not Apple's own design.

## Phase 5: Release

- [ ] Beta with 10 to 20 people.
- [ ] Check data licenses, and ask a lawyer about Apple's keyboard patents (start with US 7,957,955).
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
