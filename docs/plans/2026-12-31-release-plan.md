# KeepAwake 1.0 release plan, 2026-12-31

Findings: [audit](2026-12-31-audit.md).

## Goal

A person with an Intel or Apple silicon Mac can install KeepAwake with one download or one `brew` command, and get later versions automatically.

Done: on a clean Mac, the download opens with no Gatekeeper block, and the app updates from 1.0.0 to 1.0.1.

## Current state

| Fact | Source |
|---|---|
| 13 unit tests pass on arm64 and on x86_64 (Rosetta) | `xcodebuild test`, today, with 4 uncommitted files |
| Release build is universal (`x86_64 arm64`), 8.3 MB | `xcodebuild` and `lipo`, today |
| Minimum system is macOS 13 | `project.yml` |
| This Mac has no signing identity | `security find-identity` |
| No GitHub release exists | `gh release list` |
| macOS 26 is the last macOS for Intel | [MacRumors](https://www.macrumors.com/2025/06/09/intel-macs-no-more-updates/) |
| Official Homebrew casks must pass Gatekeeper | [Acceptable Casks](https://docs.brew.sh/Acceptable-Casks) |
| `keepawake.is-a.dev` is free today | GitHub API, 404 |
| is-a.dev bans commercial use | [Terms](https://github.com/is-a-dev/register/blob/main/TERMS_OF_SERVICE.md) |
| is-a.dev says not to use AI to write the request | [README](https://github.com/is-a-dev/register) |
| Cloudflare Pages with is-a.dev needs one API call | [Guide](https://docs.is-a.dev/guides/cloudflare-pages/) |

"Every device" means every Mac on macOS 13 or later. iPhone, Windows and Linux are not included (assumption).

## Approaches

| Approach | Cost | Buys | Risk |
|---|---|---|---|
| **A. Developer ID + notarization (recommended)** | 99 USD per year | No Gatekeeper block, official Homebrew possible | Apple account approval takes time |
| B. Free, ad-hoc signed | 0 USD | Own Homebrew tap, site, updates | Each new user must allow the app in System Settings |
| C. Mac App Store | 99 USD per year | Store trust | Sandbox work, no own updater, donation link rules |

A is recommended because it is the only one that meets the done condition. All phases except signing also work with B.

## Steps

Each phase ends with a green check. Skills load at the phase that uses them.

| # | Phase | Work | Check | Skills |
|---|---|---|---|---|
| 0 | Fix bugs | Audit 1 to 5 and 13, one test each | New tests fail before, pass after | `mattpocock:diagnosing-bugs`, `mattpocock-skills:tdd` |
| 1 | Maintainability | Audit 9, 14 to 18. Folder sources, SwiftLint only if wanted, Swift 6 warnings to zero | 0 compiler warnings in app code | `ponytail:ponytail`, `ponytail:ponytail-review`, `mattpocock-skills:codebase-design` |
| 2 | CI/CD | PR: build + test on arm64 and x86_64. Tag `v*`: universal build, sign, notarize, DMG + zip, checksums, GitHub release | A test tag makes a draft release | `addy:ci-cd-and-automation`, `addy:shipping-and-launch`, `openai:security-best-practices` |
| 3 | Updates and Homebrew | Sparkle 2 with EdDSA key, appcast on the site. Cask in `adhamhaithameid/homebrew-tap`, bumped by CI | 1.0.0 updates to 1.0.1. `brew install --cask` works on a clean Mac | `context7:find-docs` |
| 4 | UI, accessibility, interactions | Native menu and settings pass, extend `+15m/+30m/+1h`, global shortcut, Reduce Motion, text styles, VoiceOver | Xcode accessibility audit passes; light and dark screenshots | `adham-library:design`, `emil:apple-design`, `emil:write-swift`, `pbakaus:impeccable`, `wondelai:ios-hig-design` |
| 5 | Shortcuts, Siri, notifications | App Intents: start, stop, status, Focus Filter. Settings for warning time and permission state | Actions run from Shortcuts and Siri on a signed build | `context7:find-docs` |
| 6 | Stats and gamification | Local only: awake time, session count, milestones. No daily streaks, because they reward wasted power. Off switch and reset | Unit tests on totals; no network calls | `wondelai:microinteractions`, `wondelai:drive-motivation` |
| 7 | Performance | Measure first: CPU wake-ups, memory, launch. Stop the 1 s timers when nothing is visible | Idle CPU 0% in Activity Monitor; numbers saved per release | `addy:performance-optimization` |
| 8 | Website | Real download button, architecture note, install steps, privacy. Self-host fonts, screenshots, mobile and keyboard pass | Lighthouse 95+ on all four scores | `anthropics:frontend-design`, `vercel-labs:web-design-guidelines`, `cloudflare:web-perf`, `corey:copywriting`, `corey:seo-audit` |
| 9 | Hosting and domain | Cloudflare Pages deploy from CI. You write the is-a.dev pull request. Then attach the domain by API | `https://keepawake.is-a.dev` serves the site | `cloudflare:wrangler` |
| 10 | Release | Docs match the app, changelog, manual test on macOS 13 and latest, one real Intel Mac if you can borrow one | Done condition above | `write-release`, `write-docs`, `phuryn:pre-mortem` |

Order: 0, 1, 2 first. Phase 3 and 5 need phase 2. Phase 9 needs phase 8.

Not every installed skill fits. Marketing, sales, science and 3D skills stay unused.

## Risks

| Risk | Early sign |
|---|---|
| is-a.dev refuses the request, because of the donation link | Review comment on the pull request. Fallback: `pages.dev` or a paid domain |
| Siri or Focus Filter does not work without Developer ID | Action is missing in Shortcuts |
| Sparkle key is lost | No key backup after phase 3 |
| Intel slice is only tested in Rosetta | A bug report from an Intel user |
| Privacy text becomes false, because updates use the network | README still says "no internet connection" |

## Out of scope

iOS, Windows and Linux versions. Accounts, cloud sync, Mac App Store. Paid features.

## Decisions (2026-12-31)

These replace any different text above.

1. No Apple fee. Approach B: ad-hoc signed. The first-launch approval stays, so the done condition allows it once. No official Homebrew cask.
2. Phase 6: the app computes stats on the Mac and sends totals to a Cloudflare Worker with D1. Sending is off until the user turns it on. No name, no file or app data. Download counts come from GitHub. Privacy texts change in the same release.
3. Phase 3 adds an installer app for web downloads: it downloads the latest release, checks an EdDSA signature, and copies the app to Applications. Homebrew uses the zip from our own tap.
4. Phase 9: the assistant writes the is-a.dev pull request, after the site is live. Risk accepted: is-a.dev advises against AI-written requests.
5. Buy Me a Coffee stays in the repo (README, `FUNDING.yml`) and in the app. It is removed from the website.

## Progress

Phases 0 to 2: done, on branch `release/1.0`. CI passed on Intel and Apple silicon.

Phase 3: built and tested locally. A 1.0.0 app updated itself to 1.0.1 from a local server.

Phase 3 changes from the table above:

- The update feed is `appcast.xml` on each GitHub release, not on the website.
- The cask is `Casks/keepawake.rb` in this repository. It installs the latest release, so CI does not change it.

Still open: the `SPARKLE_PRIVATE_KEY` GitHub secret, a key backup, the merge to `master`, and the first release.
