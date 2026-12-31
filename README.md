<p align="center"><img src="docs/logo.png" width="96" alt="Rim's logo: a finger on the edge of a trackpad"></p>
<h1 align="center">Rim</h1>
<p align="center"><b>Shortcuts you can feel.</b><br>Hold <b>fn</b> and the edges of your MacBook's trackpad become controls. Let go and it's a normal trackpad again.</p>
<p align="center">
  <a href="https://github.com/NetanelGinsburg/rim/releases/latest/download/Rim.dmg"><b>Download for Mac</b></a> ·
  <a href="https://rim-mac.vercel.app">Website</a> ·
  <a href="CHANGELOG.md">What's new</a> ·
  <a href="https://rim-mac.vercel.app/support">Support me</a>
</p>

<p align="center"><img src="docs/laptop.gif" width="520" alt="A finger slides along the bottom edge of a MacBook's trackpad and a video of a rocket moves with it, while the notch counts the steps"></p>

Free and open source, with no account.

## What it does

![Rim's own demonstration: slide along the bottom to move through a video, slide up the side to zoom, tap a button on top to move a window, draw a square to take a screenshot](docs/demo.gif)

| On the trackpad, while you hold fn | What happens |
|---|---|
| **Slide** along the left, right or bottom edge | Undo, zoom, move through a video, switch tabs or chats: one step at a time. You feel a tick for every step, and sliding back takes it back |
| **Tap** the top edge | Up to four buttons. They run when you lift your finger |
| **Draw** in the middle | A square takes a screenshot, a heart types ❤️, a triangle opens screen recording and a Z turns off the display |

What you are doing drops down from the notch:

<img src="docs/notch.png" width="560" alt="Four browser buttons under the notch, with Reopen tab selected">

## Examples

These come ready-made. You can change every one of them, and add any app. [Why these controls](docs/presets.md).

| In | Left edge | Right edge | Bottom edge | Top buttons |
|---|---|---|---|---|
| **Browsers** | Back and forward | Zoom | Move through a video | New tab, Close tab, Reopen tab, Copy link |
| **Claude** | Undo and redo | Zoom | Switch chats | Approve, Next waiting, Screenshot, Stop |
| **WhatsApp** | Undo and redo | Zoom | Switch chats | Search, Mark unread, Send photo, Snap & paste |
| **Spotify** | Back and forward | Spotify's volume | Move through the song | Search, Like, Shuffle, Repeat |
| **Bambu Studio** | Undo and redo | Layers | Switch apps | Lay flat, Arrange, Slice, Print |
| **Everything else** | Undo and redo | Zoom | Move through a video | Screenshot, Record, Left half, Right half |

![Rim's window with the browser pad on a drawing of the trackpad, and the settings of its bottom edge](docs/customize.png)

### Draw it and it happens

![A square takes a screenshot, a heart types a heart in a chat, a triangle opens screen recording](docs/shapes.gif)

Change what a shape does, or teach Rim a new one by drawing it three times.

### Make it yours

- **Pick commands** from an app's own menus, open another app, or record a shortcut.
- **Find best controls:** Rim looks up useful buttons and slides for any app, on the web or in the app's own menus, and you
  choose which ones to use.
- **Describe what you want** in your own words, and Rim finds or makes the shortcut: "lock my screen", "select everything and
  copy it", "archive this chat". Apple's own model reads your words on your Mac. If no menu has it, Rim looks for the shortcut
  on the web. The keys always come from a menu, a website or Rim's own list, never from the AI.
- **Ask your own AI:** "Set up Rim for Spotify. I skip songs a lot and like the good ones." See [the AI connector](#the-ai-connector).

## Install

1. [Download Rim.dmg](https://github.com/NetanelGinsburg/rim/releases/latest/download/Rim.dmg), open it and drag **Rim** into **Applications**.
2. Open Rim from Applications. macOS warns that it can't verify Rim, because Rim isn't registered with Apple's paid developer program.
   Press **Done**, not Move to Trash.
3. Go to **System Settings → Privacy & Security**, scroll down and press **Open Anyway**. You only do this once.
4. Allow Rim under **Accessibility** when it asks. Rim needs this to press shortcuts for you, to read app menus, and to keep
   the pointer still while you slide.

### What you need

- A MacBook with a haptic (Force Touch) trackpad and macOS 14 or later. The display is designed for a notch.
- For "Describe what you want": macOS 26 or later with Apple Intelligence turned on. "Find best controls" also uses it to put the
  most useful commands first, but works without it.
- Optional: [Claude Code](https://code.claude.com), signed in, for more thorough research. It counts toward your Claude plan.

Everything else works without the last two.

**Rim has only been tested on one M5 MacBook with macOS 27.** The download also contains a version for Intel MacBooks, which nobody has tried
yet. If you use Rim on another Mac, please [tell me how it went](../../issues).

### Build it yourself

You need Xcode 26 or later.

```bash
git clone https://github.com/NetanelGinsburg/rim.git
cd rim
scripts/build.sh
cp -R build/Rim.app /Applications/
open /Applications/Rim.app
```

If you build without an Apple Development certificate, macOS asks for the Accessibility permission again after every build.

## Use it

1. Hold **fn** (you can choose another key).
2. Slide along the left, right or bottom edge, tap a button on the top edge, or draw a shape in the middle.
3. Let go of the key.

Changed your mind about a button? Slide down off it before you lift your finger. Two-finger scrolling
always works as usual. If you turn off every shape, the middle of the trackpad stays normal too.

**How to use** in Rim's window lets you practise. While that window is in front, nothing is pressed for real.

![The guide, with a drawing of the trackpad and three steps](docs/guide.png)

## Settings

<img src="docs/menu.png" width="330" alt="Rim's menu bar panel with the current pad, vibration and pause">

Click Rim in the menu bar to see the current app's pad, change the vibration or pause Rim. The settings page also lets you
choose the key you hold (a single key such as fn, right ⌘ or right ⇧, or two together such as ⌃⌥), the edge width and the slide speed, hide the notch display, turn off
drawing, choose apps that Rim leaves alone, and open Rim at login.

If fn also opens the emoji window or switches your language, open System Settings → Keyboard and set “Press 🌐 key to” to
“Do Nothing”, or choose another key in Rim.

Still learning what each edge does? Turn on **Show labels at the screen's edges**. While you hold the key, the left, right and bottom of
your screen say what each slide does.

![The settings page](docs/settings.png)

## The AI connector

The AI you already use can set up your controls, your shapes and Rim's settings. Ask it: “Set up Rim for Spotify.”

1. In Rim's settings, choose your AI.
2. Press the button. For Claude and ChatGPT, press Install in the app that opens. For Gemini, Grok and other AIs, paste the message
   that Rim copied, and the AI connects itself.

This works with AI apps on your Mac that support MCP, the standard way for an AI to use an app. AI websites can't reach your Mac.
In ChatGPT's app, use a Codex chat.

Rim has to be open. The AI can read your pads, shapes and settings, the names of your apps and the shortcuts in their menus, and change
pads, shapes and settings. It can't press anything. Commands that quit or delete are refused unless the AI says you asked for them.
Ask it to undo, and it takes its last change to your controls or shapes back.

## Privacy

- Rim collects nothing. It goes online once a week to check for a new version, and otherwise only when you ask it to research
  an app or describe a control that is in no menu.
- **Checking for updates** reads one small file with the newest version number from [Rim's website](https://rim-mac.vercel.app). It sends
  nothing about you or your Mac, and never downloads or installs anything. You can turn the weekly check off in Rim's settings, under About.
- Rim remembers the day you first used it, only on your Mac, to ask after three months, then every six, if you want
  to support it. **Don't ask again** ends that.
- **Search with AI** (Search the web, on Macs without Apple Intelligence) sends the app's name in a search to [Exa](https://exa.ai), or to [Firecrawl](https://firecrawl.dev) if
  Exa doesn't answer. Both have a free limit for each person. Rim reads the pages they find on your Mac.
- **Ask Claude Code**, shown if you're signed in to it, starts your own copy of Claude Code. It sends Claude the app's name and
  its menu commands, and can search the web but not read your files or run commands.
- It watches modifier keys and mouse events. It does not read what you type, except the shortcut you press while recording
  one in its window.
- "Describe what you want" and the order of "Find best controls" use Apple's on-device model.
- **When no menu has what you describe**, a few words that say what you want go into the same web search, with the app's name.
  Text you ask Rim to type isn't searched for.
- **The AI connector** is off until you connect an AI. What an AI reads goes wherever that AI sends its messages. Rim itself
  sends nothing: AIs reach it through a file on your Mac that only your user account can open.
- Your drawings stay on your Mac.
- Your pads are saved in `~/Library/Application Support/Rim/pads.json`.

## Good to know

Rim reads the trackpad and plays its ticks through `MultitouchSupport`, a private Apple framework. Apple can change it in
any macOS update, and an app that uses it can't be in the Mac App Store.

## Remove it

Quit Rim from the menu bar, then delete it from Applications. To delete your pads too, remove the
`~/Library/Application Support/Rim` folder.

## Support and contact

Rim is free, and I make it on my own. If it makes your day a little easier, you can [support me](https://rim-mac.vercel.app/support).
Questions? Open an [issue](../../issues), or write to me: my email is at the bottom of [the website](https://rim-mac.vercel.app).

## Contributing

Bug reports, ideas and new pads are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains how the code is laid out.

## Thanks

- [ZincWolf Trackpad](https://zincwolf.app/trackpad) for the idea of a trackpad with controls.
- [Ledge](https://github.com/CTAGRAM/ledge) for ideas for the settings.

Rim's code is its own. It is not connected to either project, or to Apple.

The AI logos in the introduction come from [Lobe Icons](https://github.com/lobehub/lobe-icons) (MIT License, © 2023 LobeHub). They
belong to their owners and only show which AIs can connect.

## License

Made by Netanel Ginsburg. [MIT](LICENSE): free to use, change and share, as long as the copyright line and the license stay with it. The
same terms are in Rim's settings, under About.
