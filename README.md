<img src="docs/logo.png" width="96" alt="Rim's logo: a finger on the edge of a trackpad">

# Rim

Hold **right ⌘** and the edges of your MacBook's trackpad become controls. Let go and it is a normal trackpad again.

![Rim's window, showing the browser pad on a drawing of the trackpad](docs/customize.png)

- **Left, right and bottom edge:** slide to undo, zoom, or switch tabs, chats and apps, one step at a time. You feel a
  tick for every step, and sliding back takes it back.
- **Top edge:** up to four buttons. They run when you lift your finger.
- **A different pad for each app.** Rim comes with pads for browsers, Claude, Bambu Studio and WhatsApp, and an
  everyday pad for everything else. You can add any app. [Why these controls](docs/presets.md).
- **Your own controls:** pick commands from an app's menus, open another app, or record a shortcut.
- **Find best controls:** an AI sets up the pad for any app, and you can undo it or change it afterwards. It researches
  the app on the web or chooses from the app's own menus. Free, with no account.
- **Describe what you want** in your own words and Rim suggests matching commands. This runs on your Mac with Apple's
  own model. It sometimes finds nothing, so the full list is always there too.

What you are doing drops down from the notch:

![Four browser buttons under the notch, with Reopen tab selected](docs/notch.png)

## What you need

- A MacBook with a haptic (Force Touch) trackpad and macOS 14 or later. The display is designed for a notch.
- Xcode 26 or later, to build it.
- For "Describe what you want" and choosing controls from menus: macOS 26 or later with Apple Intelligence turned on.
- For web research: Apple Intelligence as above, or the free app [Ollama](https://ollama.com) with the open-source model Qwen
  (`ollama pull qwen3.5:4b`, a 4 GB download). If you have [Claude Code](https://code.claude.com), Rim can use that too; it
  counts toward your Claude plan.

Everything else works without these.

Rim has only been tested on one M5 MacBook with macOS 27. If you try it on another Mac, please
[tell us how it went](../../issues).

## Install

There is no ready-made download yet, so you build it yourself:

```bash
git clone https://github.com/NetanelGinsburg/rim.git
cd rim
scripts/build.sh
cp -R build/Rim.app /Applications/
open /Applications/Rim.app
```

macOS will ask you to allow Rim under **System Settings → Privacy & Security → Accessibility**. Rim needs this to press
shortcuts for you, to read app menus, and to keep the pointer still while you slide.

If you build without an Apple Development certificate, macOS asks again after every build.

## Use it

1. Hold **right ⌘**.
2. Slide along the left, right or bottom edge, or tap a button on the top edge.
3. Let go of the key.

Changed your mind about a button? Slide down off it before you lift your finger. The middle of the trackpad and
two-finger scrolling always work as usual.

**How to use** in Rim's window lets you practise. While that window is in front, nothing is pressed for real.

![The guide, with a drawing of the trackpad and three steps](docs/guide.png)

## Settings

<img src="docs/menu.png" width="330" alt="Rim's menu bar panel with the current pad, vibration and pause">

Click Rim in the menu bar to see the current app's pad, change the vibration or pause Rim. The settings page also lets you
choose the key you hold (right ⌘, right ⌥ or fn) and the edge width, hide the notch display, and open Rim at login.

![The settings page](docs/settings.png)

## Privacy

- Rim collects nothing, and goes online only when you ask it to research an app.
- **Research on the web** sends the app's name in a search to [Exa](https://exa.ai), or to [Firecrawl](https://firecrawl.dev) if
  Exa doesn't answer. Both have a free limit for each person. An AI on your Mac reads the pages they find.
- **Research with Claude Code** starts your own copy of Claude Code. It sends Claude the app's name and
  its menu commands, and can search the web but not read your files or run commands.
- It watches modifier keys and mouse events. It does not read what you type, except the shortcut you press while recording
  one in its window.
- "Describe what you want" and "Choose from menus" use Apple's on-device model.
- Your pads are saved in `~/Library/Application Support/Rim/pads.json`.

## Good to know

Rim reads the trackpad and plays its ticks through `MultitouchSupport`, a private Apple framework. Apple can change it in
any macOS update, and an app that uses it can't be in the Mac App Store.

## Remove it

Quit Rim from the menu bar, then delete it from Applications. To delete your pads too, remove the
`~/Library/Application Support/Rim` folder.

## Contributing

Bug reports, ideas and new pads are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains how the code is laid out.

## Thanks

- [ZincWolf Trackpad](https://zincwolf.app/trackpad) for the idea of a trackpad with controls.
- [Ledge](https://github.com/CTAGRAM/ledge) for ideas for the settings.

Rim's code is its own. It is not connected to either project, or to Apple.

## License

[MIT](LICENSE)
