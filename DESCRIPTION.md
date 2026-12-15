# Azeradioth

**Your music, right inside WoW Forever.**

> ### ⚠ You also need the free Azeradioth Helper (Windows)
> WoW addons can't talk to music apps, and CurseForge doesn't allow programs in addons. The small, open-source helper does that part.
> **[⬇ Download the helper on GitHub](https://github.com/Kohoutek1337/Azeradioth)**: run `AzeradiothHelper.exe` once, then type `/reload`. That's it, it starts with Windows from then on.
> Forgot it? The addon tells you in-game and shows the link (`/azr helper`).

![The optional Car Radio skin](https://raw.githubusercontent.com/Kohoutek1337/Azeradioth/main/brand/radio_ingame.gif)

See what's playing, with cover, and play, pause, skip, jump and change the volume without ever leaving the game. Spotify, Apple Music, Amazon Music, TIDAL, Deezer, YouTube Music in your browser and more. Keep it as a cozy card, a slim bar, a line of text, tucked into your chat tabs, or as a glowing **Car Radio**.

## Features

- **Now playing**: title, artist and cover, with an animated "playing" icon.
- **Controls**: Previous, Play/Pause, Next, Shuffle and Volume, by button, left-click, mouse wheel, key binding or macro.
- **Progress bar**: click anywhere to jump in the song.
- **Five layouts**
  - *Card*: cover, title, artist, progress and buttons
  - *Bar*: one slim line
  - *Text only*: just the song, no frame
  - *Chat tab bar*: buttons and song right next to your chat tabs, no extra window
  - *Car Radio*: an optional skin with a dot-matrix display (see below)
- **Car Radio**
  - Big scrolling title, artist, time and progress on a glowing dot-matrix display, with an RDS line showing your music app and the zone you're in.
  - A volume knob with an LED ring (scroll or drag), slim transport buttons, six body colors.
  - Display animations: dolphin, dragon, fishing bobber, campfire, random, or *What you're doing*: campfire while resting, bobber while fishing, dragon in combat, a celebration on level up.
  - Optional station row that lights up where you are: PvP, Quest, Dungeon, Raid, City, Inn.
- **TA (traffic announcement)**: your music turns down while the game talks to you (Spoken voice lines, text to speech, talking heads, cinematics) and comes back up afterwards. Other addons can use it: `Azeradioth:Duck("MyAddon", true/false)`.
- **Speaks your language**: English, Deutsch, Français, Español, Italiano, Português, Русский, 한국어, 简体中文, 繁體中文, following your WoW client.
- **Any music app**: follows the app that's playing, or the one you choose. Volume control for every app.
- **13 themes**: Cozy, Azeroth, Parchment, Midnight Glass, Catppuccin Mocha, Rose Pine, Tokyo Night, Dracula, Nord, Elwynn, Minimal, your class color, or your own colors.
- **WoW fonts**: Friz Quadrata, Arial Narrow, Morpheus or Skurri, any size. Long titles scroll.
- **Share it**: `/azr np` tells your group or guild what you're listening to.
- **Songs in chat**: optional "[Azeradioth] Now playing: ..." whenever a new song starts.
- **Customize everything**: border, scale, width, background opacity, buttons on mouseover, fade until mouseover, hide in combat, hide while nothing plays.
- **Action bar macros**: drag Play/Pause, Previous, Next, Shuffle, Show/Hide, Share and Car Radio straight from the settings onto your bars.
- **In the game menu**: Options > AddOns > Azeradioth, the AddOns button at the minimap, right-click the player or `/azr config`.
- **Key bindings**: Options > Key Bindings > AddOns > Azeradioth.

## Requirements

- Windows 10 or 11 (64-bit). macOS and Linux are planned.
- A music app that shows up in Windows' media controls: Spotify Desktop, Apple Music, Amazon Music, TIDAL, Deezer, a browser, and many more.
- WoW in **windowed** or **borderless fullscreen** mode.
- The free **Azeradioth Helper** from [GitHub](https://github.com/Kohoutek1337/Azeradioth) (see below).

## Why a helper?

WoW addons cannot talk to other programs. The Azeradioth Helper is a tiny, open-source Windows program that sits between WoW and your music app:

- **Music to WoW**: the helper reads the song from Windows' media controls and writes it into the addon's folder; the addon reads it from there.
- **WoW to music**: when you press a button, the addon shows a tiny, very dark mark in the bottom-left corner of the screen for a split second. The helper reads only those few pixels, only while WoW is the active window.

It sends no data anywhere (it only checks GitHub for its own updates, which you can switch off), needs no Spotify login, does not read or change the game's memory, and does not automate anything in the game.

## Installation

1. Install Azeradioth from CurseForge like any other addon.
2. Open **[github.com/Kohoutek1337/Azeradioth](https://github.com/Kohoutek1337/Azeradioth)** and click the first download link, **Helper for Windows (AzeradiothHelper.exe)**.
3. Double-click `AzeradiothHelper.exe` **once**. It installs itself, starts with Windows from now on, shows a small icon in the tray (next to the clock) and keeps itself up to date.
4. Play some music, start WoW, type `/reload` once.

Windows may ask whether to run a program from the internet: the helper is open source and every download comes with checksums and a build attestation on GitHub.

`/azr status` shows whether the helper is connected, `/azr helper` brings up the download link. The tray icon shows what the helper sees and has a menu (music app, start with Windows, log). To remove the helper: tray icon > *More* > *Uninstall helper…*.

## Links

- **Download, source code and help**: [github.com/Kohoutek1337/Azeradioth](https://github.com/Kohoutek1337/Azeradioth)
- **Bugs and ideas**: [GitHub issues](https://github.com/Kohoutek1337/Azeradioth/issues)
- **Code signing policy**: [CODE_SIGNING.md](https://github.com/Kohoutek1337/Azeradioth/blob/main/CODE_SIGNING.md) · **Privacy policy**: [PRIVACY.md](https://github.com/Kohoutek1337/Azeradioth/blob/main/PRIVACY.md)
- **Changelog**: [CHANGELOG.md](https://github.com/Kohoutek1337/Azeradioth/blob/main/CHANGELOG.md)
- **How it works** in detail: [PROTOCOL.md](https://github.com/Kohoutek1337/Azeradioth/blob/main/docs/PROTOCOL.md)

## Slash commands

- `/azr` show or hide the player, `/azr config` settings
- `/azr play | next | prev | shuffle | repeat | vol <0-100>`
- `/azr np [party | raid | guild | say]` share the song
- `/azr layout card | bar | text | chat | radio`, `/azr theme <name>`, `/azr macros`
- `/azr radio` Car Radio on/off, `/azr body <color>`, `/azr anim <name>`
- `/azr player auto | spotify | apple | amazon | tidal | deezer | browser`
- `/azr ta` TA on/off, `/azr ta test`
- `/azr helper` download & help for the helper, `/azr status`
- `/azr announce | lock | unlock | reset | scale <0.5-2> | debug`

## Notice

The helper reads a few screen pixels that the addon draws itself. Blizzard has not approved third-party programs like this one. Use it at your own discretion.

Azeradioth is open source (MIT) and not affiliated with or endorsed by Spotify, Apple, Amazon, TIDAL, Deezer, Pioneer or Blizzard Entertainment. All artwork is original.
