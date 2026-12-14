# CozyTunes

**Your Spotify music, right inside WoW Forever.**

CozyTunes shows what Spotify Desktop is playing and lets you play, pause and skip without ever leaving the game. Keep it as a cozy little card, a slim bar, or just a line of text that blends into your UI.

## Features (0.3.1)

- **Now playing**: title, artist and an animated "playing" icon, updated every second.
- **Controls**: Previous, Play/Pause and Next by button, left-click, mouse wheel, key binding or macro.
- **Four layouts**
  - *Card*: compact two-line player with buttons
  - *Bar*: one slim line
  - *Text only*: just the song, no frame, ideal under the minimap
  - *Chat tab bar*: buttons and song right next to your chat tabs, no extra window
- **Songs in chat** (experimental): `[CozyTunes] Now playing: Title - Artist` in WoW's chat font whenever a new song starts.
- **11 themes**: Cozy, Azeroth, Parchment, Midnight Glass, Catppuccin Mocha, Rose Pine, Tokyo Night, Dracula, Nord, Elwynn, Minimal. Or create your own colors.
- **Customize everything**: border style, font (incl. WoW chat font), scale, width, background opacity, text shadow, buttons on mouseover, fade out until mouseover, hide in combat.
- **Action bar macros**: drag Play/Pause, Previous, Next and Show/Hide from the settings straight onto your action bars.
- **In the game menu**: Options > AddOns > CozyTunes, the AddOns button at the minimap, right-click the player or `/ctunes config`.
- **Key bindings**: Options > Key Bindings > AddOns > CozyTunes.

## Requirements

- Windows 10 or 11 (64-bit)
- Spotify Desktop app (not the web player)
- WoW in **windowed** or **borderless fullscreen** mode
- The **CozyTunes Helper** (see below)

## Why a helper?

WoW addons cannot talk to other programs or the internet. The CozyTunes Helper is a tiny Windows program (92 KB) that sits between WoW and Spotify:

- **Spotify to WoW**: the helper reads the current track from Spotify's window and writes it as an image into the addon folder. The addon colors and arranges it.
- **WoW to Spotify**: when you press a button, the addon shows a tiny, very dark 18x3 pixel mark in the bottom-left corner of your screen for a split second. The helper reads only those few pixels while WoW is the active window and tells Spotify to play, pause or skip.

The helper does not read game memory, does not touch the WoW client, does not automate anything in the game, never goes online and needs no Spotify login.

## Installation

1. Install CozyTunes like any other addon.
2. Download the CozyTunes Helper and put `CozyTunesHelper.exe` into `Interface\AddOns\CozyTunes\Helper\`.
3. Double-click `CozyTunesHelper.exe` **once**. It installs itself, starts with Windows from now on and updates itself with the addon.
4. Play something in Spotify Desktop and type `/reload` in WoW.

`/ctunes status` shows whether the helper is connected. If something does not work, the helper writes a log to `%LOCALAPPDATA%\CozyTunes\helper.log`.
To remove the helper: run `CozyTunesHelper.exe --uninstall`.

## Slash commands

- `/ctunes` show or hide the player
- `/ctunes config` open the settings
- `/ctunes play | next | prev`
- `/ctunes layout card | bar | text | chat`
- `/ctunes announce` songs in chat on/off
- `/ctunes theme <name>`
- `/ctunes macros` create the action bar macros
- `/ctunes lock | unlock | reset | scale <0.5-2> | status | debug`

## Known limitations

- No cover art and no progress bar yet (Spotify's window only shows artist and title).
- Song names in chat are images: they can't be copied or linked to other players.
- Controls only work while WoW is the active window.
- Exclusive fullscreen may hide the pixel mark from the helper; use windowed or borderless fullscreen.

## Notice

The helper reads a few screen pixels that the addon draws itself. Blizzard has not approved third-party programs like this one. Use it at your own discretion.

CozyTunes is not affiliated with or endorsed by Spotify or Blizzard Entertainment.
