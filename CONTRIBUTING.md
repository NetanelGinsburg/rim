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
| `Sources/Rim/Settings` | Rim's window |
| `Sources/Rim/Suggester.swift` | "Describe what you want" |
| `Sources/Rim/PadResearch.swift` | "Find best controls": asks an AI |
| `Sources/Rim/WebResearch.swift` | Free web research: the search, and the models that read the pages |
| `Sources/RimCore/WebNotes.swift` | Cuts web pages down to their shortcuts, and checks the AI's picks against them |
| `Sources/RimCore/PadProposal.swift` | Checks the AI's answer before it reaches a pad |
| `Sources/RimCore/OlderPads.swift` | Updates pads nobody edited when the starting pads change |
| `Sources/FeelTest` | A small app for trying vibrations. Run `scripts/feel-test.sh`. |
| `scripts/icon.swift` | Draws the logo |

## Ideas behind Rim

- **Don't copy the top row of the keyboard.** Volume, brightness and media already have keys.
- **At most four buttons** on the top edge, so you can hit them without looking.
- **One tick for each step,** fired from the trackpad's own thread so it stays in step with the finger.
- **The middle of the trackpad and two-finger gestures stay normal.**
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

`--settings` takes a pad ID, `guide`, `settings` or `menu`; add `--light` for light mode. `--demo` takes `buttons`, `touched`,
`steps` or `apps`.

## Good to know

Files in `RimCore` that use `CGSize` must `import CoreGraphics`. Without it, the release build crashed the Swift compiler.
