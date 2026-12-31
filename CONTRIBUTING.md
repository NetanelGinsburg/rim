# Contributing to Rim

Thanks for helping. For anything bigger than a small fix, please open an issue first so we can agree on the idea.

## Build and test

```bash
scripts/build.sh   # builds build/Rim.app
swift test         # runs the tests
```

Quit any running copy of Rim before you open a new build.

## Where things are

| Place | What it does |
|---|---|
| `Sources/RimCore` | Touches, haptics, pads and `PadEngine`, the gesture logic. No interface. |
| `Sources/RimCore/StandardPads.swift` | The pads Rim starts with |
| `Sources/RimCore/MultitouchLibrary.swift` | Everything that touches Apple's private framework |
| `Sources/Rim` | The app: hold key and pointer, running actions, notch display, menu bar panel |
| `Sources/Rim/EdgeLabels.swift` | The labels at the edges of the screen |
| `Sources/Rim/Settings` | Rim's window |
| `Sources/Rim/Settings/WelcomeOptions.swift` | The introduction's page with settings to try |
| `Sources/Rim/Settings/AboutRim.swift` | Who made Rim, the website link and the terms of use |
| `Sources/Rim/Updates.swift` | Checks for updates every week and on request: compares with `website/latest.json` on the website. `RimCore/UpdateSchedule.swift` decides when |
| `Sources/Rim/Settings/UpdateRow.swift` | The update button and the switch for the weekly check |
| `Sources/Rim/Theme.swift` | Rim's blue and the practice banner |
| `Sources/Rim/Settings/SupportSheet.swift` | The support message and its picture. `RimCore/SupportInvite.swift` decides when |
| `website/` | The website, https://rim-mac.vercel.app (plain files, no build step) |
| `website-source/` | Blender scripts that draw the website's laptop, rocket and wallpaper |
| `Sources/Rim/Suggester.swift` | "Describe what you want": picks from a list of commands |
| `Sources/Rim/ShortcutMaker.swift` | "Describe what you want": understands the words, builds the control, searches the web |
| `Sources/RimCore/AgentServer.swift`, `AgentTools.swift` | What AI agents say and may do (MCP). Every change is checked here |
| `Sources/Rim/AgentLink.swift` | `Rim --mcp`, which an agent starts, and how it reaches the running Rim |
| `Sources/Rim/AgentExtensions.swift` | Rim as Claude's extension and ChatGPT's plugin, and the list of AIs |
| `Sources/Rim/Settings/WelcomeView.swift`, `WelcomePages.swift` | The introduction on first launch |
| `Sources/Rim/Settings/Demo.swift` | The finger that shows moves by itself, and the picture of the screen |
| `Sources/Rim/Settings/ConnectAgent.swift` | The AI connector, in the settings and the introduction |
| `Sources/Rim/Settings/AILogos.swift` | The AI logos that move around the trackpad |
| `Sources/Rim/Settings/AIGlow.swift` | The rainbow that shows an AI is working. Used for nothing else |
| `Sources/RimCore/WishMatch.swift` | Finds apps and commands by name while typing, without AI |
| `Sources/RimCore/SystemShortcuts.swift` | Shortcuts of macOS itself |
| `Sources/Rim/PadResearch.swift` | "Find best controls": gathers shortcuts, asks an AI only for their order |
| `Sources/Rim/WebSearch.swift` | Free web search |
| `Sources/RimCore/ShortcutList.swift` | Reads shortcuts out of web pages, without an AI |
| `Sources/RimCore/ControlOptions.swift` | Ranks what was found and offers buttons and slides |
| `Sources/RimCore/DrawnShape.swift` | The shapes, and how a drawing is recognized |
| `Sources/RimCore/PadProposal.swift` | Finds pairs for slides, and refuses risky commands |
| `Sources/RimCore/OlderPads.swift` | Updates pads nobody edited when the starting pads change |
| `Sources/FeelTest` | A small app for trying vibrations. Run `scripts/feel-test.sh`. |
| `scripts/dmg/` | The window people see when they open the download |
| `scripts/icon.swift` | Draws the logo |

## Ideas behind Rim

- **Don't copy the top row of the keyboard.** Volume, brightness and media already have keys.
- **At most four buttons** on the top edge, so you can hit them without looking.
- **One tick for each step,** fired from the trackpad's own thread so it stays in step with the finger.
- **Two-finger gestures stay normal,** and so does the middle when no shape is turned on.
- **A drawing that isn't clear does nothing.** That is better than running the wrong thing.
- **Plain Mac design:** system font and controls, one accent colour, light and dark.

## Adding a pad

Add it to `StandardPads.swift` with the app's bundle ID. Check every shortcut in the real app first, and say why you chose it in
`docs/presets.md`. If you change a pad that was already released, add the old one to `OlderPads.swift`. Shortcuts are sent as
physical keys, so they also work with non-English keyboard layouts.

## Screenshots

These open Rim without saving any changes:

```bash
build/Rim.app/Contents/MacOS/Rim --settings browser
build/Rim.app/Contents/MacOS/Rim --demo buttons com.google.Chrome
```

`--settings` takes a pad ID, `shapes`, `guide`, `settings` or `menu`; add `--light` for light mode. `--demo` takes `buttons`, `touched`,
`steps` or `apps`.

## Releasing a version

1. Raise the version in `scripts/build.sh` and `website/latest.json`, and write it in `CHANGELOG.md`.
2. Run `swift test`, then `scripts/build.sh --release`.
3. Make a GitHub release with `build/Rim.dmg`. Keep that file name: the website's download button uses it.
4. Put `website/` online.

## Good to know

Files in `RimCore` that use `CGSize` must `import CoreGraphics`. Without it, the release build crashed the Swift compiler.
