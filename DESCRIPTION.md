# Azeradioth

**Your music, right inside WoW Forever.**

See what's playing, with cover, and play, pause, skip, jump and change the volume without ever leaving the game. Keep it as a cozy card, a slim bar, a line of text, or tucked into your chat tabs.

## Features

- **Now playing**: title, artist and cover, with an animated "playing" icon.
- **Controls**: Previous, Play/Pause, Next, Shuffle and Volume, by button, left-click, mouse wheel, key binding or macro.
- **Progress bar**: click anywhere to jump in the song.
- **Four layouts**
  - *Card*: cover, title, artist, progress and buttons
  - *Bar*: one slim line
  - *Text only*: just the song, no frame
  - *Chat tab bar*: buttons and song right next to your chat tabs, no extra window
- **13 themes**: Cozy, Azeroth, Parchment, Midnight Glass, Catppuccin Mocha, Rose Pine, Tokyo Night, Dracula, Nord, Elwynn, Minimal, your class color, or your own colors.
- **WoW fonts**: Friz Quadrata, Arial Narrow, Morpheus or Skurri, any size. Long titles scroll.
- **Share it**: `/azr np` tells your group or guild what you're listening to.
- **Songs in chat**: optional "[Azeradioth] Now playing: ..." whenever a new song starts.
- **Customize everything**: border, scale, width, background opacity, buttons on mouseover, fade until mouseover, hide in combat, hide while nothing plays.
- **Action bar macros**: drag Play/Pause, Previous, Next, Shuffle, Show/Hide and Share straight from the settings onto your bars.
- **In the game menu**: Options > AddOns > Azeradioth, the AddOns button at the minimap, right-click the player or `/azr config`.
- **Key bindings**: Options > Key Bindings > AddOns > Azeradioth.

## Requirements

- Windows 10 or 11 (64-bit). macOS and Linux are planned.
- Spotify Desktop (full support). Play/pause/skip also work with most other music apps.
- WoW in **windowed** or **borderless fullscreen** mode.
- The free **Azeradioth Helper** (see below).

## Why a helper?

WoW addons cannot talk to other programs. The Azeradioth Helper is a tiny, open-source Windows program that sits between WoW and your music app:

- **Music to WoW**: the helper reads the song from Windows' media controls and writes it into the addon's folder; the addon reads it from there.
- **WoW to music**: when you press a button, the addon shows a tiny, very dark mark in the bottom-left corner of the screen for a split second. The helper reads only those few pixels, only while WoW is the active window.

It never connects to the internet, needs no Spotify login, does not read or change the game's memory, and does not automate anything in the game.

## Installation

1. Install Azeradioth like any other addon.
2. Download the helper from the GitHub releases (github.com/Kohoutek1337/Azeradioth/releases) and put `AzeradiothHelper.exe` into `Interface\AddOns\Azeradioth\Helper\`.
3. Double-click it **once**. It installs itself, starts with Windows from now on and updates itself together with the addon.
4. Play something in Spotify and start WoW.

`/azr status` shows whether the helper is connected. Something not working? The helper writes a log to `%LOCALAPPDATA%\Azeradioth\helper.log`.
To remove the helper: run `AzeradiothHelper.exe --uninstall`.

## Slash commands

- `/azr` show or hide the player, `/azr config` settings
- `/azr play | next | prev | shuffle | repeat | vol <0-100>`
- `/azr np [party | raid | guild | say]` share the song
- `/azr layout card | bar | text | chat`, `/azr theme <name>`, `/azr macros`
- `/azr announce | lock | unlock | reset | scale <0.5-2> | status | debug`

## Notice

The helper reads a few screen pixels that the addon draws itself. Blizzard has not approved third-party programs like this one. Use it at your own discretion.

Azeradioth is open source (MIT) and not affiliated with or endorsed by Spotify or Blizzard Entertainment.
