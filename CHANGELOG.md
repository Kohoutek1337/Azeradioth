# Azeradioth Changelog

## 0.5.6

### Fixed
- **"Out of date" on the live game**: 0.5.5 was marked for patch 1.60.2 only, which so far is just on the test realm (PTR); live servers still run 1.60.1. The addon now declares both (`## Interface: 16001, 16002`), so it loads normally on live and on the PTR, and the CurseForge file is tagged for both versions. Thanks to realsavvyg for the report!

## 0.5.5

### Changed
- Prepared for WoW Forever 1.60.2 (interface 16002). Nothing else in 1.60.2 affects Azeradioth.

## 0.5.4

### Fixed
- **"FontString:SetText(): Font not set"** right after logging in with the Car Radio: the hidden card kept updating its time display, which never got a font in that layout. The card now rests while the radio is shown, and every text gets the game's font first, also when a font file can't be loaded.
- The tests now log in with every layout.

## 0.5.3

### Fixed
- **"Azeradioth was blocked" (ADDON_ACTION_BLOCKED)**: since 0.5.1 the addon wrote to one of the game's own variables when it set up the helper-download window. That "tainted" Blizzard's interface, and the game then blamed Azeradioth for blocked actions. The addon no longer touches it.
- The tests now check that the addon never writes a global variable of the game.

### Changed
- **Car Radio volume**: while you turn the knob (scroll or drag), the display shows the volume like a real radio: `VOL 64` and a bar, then the song comes back. Before, the tooltip stayed at the old value or disappeared while dragging.
- **Car Radio without the big tooltip**: hovering the radio or its knob no longer opens a tooltip; everything is on the display. (It still appears when the helper is missing, with the way to the download.)

## 0.5.2

### Added
- **Every WoW client language**: German, French, Spanish (also Mexico), Italian, Brazilian Portuguese, Russian, Korean, Simplified and Traditional Chinese. The addon follows your client's language, the helper's tray menu follows Windows. Corrections are welcome: each language is a plain text file in `tools/locales/`.
- **The helper updates itself**: once a day, only while WoW isn't running, it looks for a new version on GitHub, checks it against the published SHA-256 checksum and installs it. No personal data is sent. Tray menu > More > *Update automatically* (on/off) and *Check for updates now*. After an update the tray says so.
- The installer window tells you what the helper does to your system (autostart, update check) and that both can be switched off.
- Privacy policy, code signing policy and code of conduct in the repository.

### Changed
- In Russian, Korean and Chinese clients the player uses the game's own font, so text no longer shows up as boxes. Song titles the radio display can't show use that font too.
- The helper-missing window points to the helper download at the top of the GitHub page.

## 0.5.1

### Added
- **Helper missing? The addon tells you**: a window with the download link (copy it with Ctrl+C), also when the helper isn't running or is older than the addon. Clicking the player does the same while there's no helper. `/azr helper` brings it back any time, *Don't remind me* stops the window (the chat line stays).
- A *Helper: download & help* button in the settings.

### Changed
- Tray menu: *Restart* and *Uninstall* moved into a *More* submenu, so they can't be clicked by accident. *Quit* is the last item.
- The CurseForge description leads with the helper download.

## 0.5.0 - Radio

**Please close WoW completely before updating** (new addon files are only picked up at a full start). The running helper updates itself.

### Added
- **Car Radio**, an optional skin (layout "Car Radio", `/azr radio`). Your normal layout stays one click away.
  - Dot-matrix display: big scrolling title, artist, progress, time, RND/RPT indicators and an RDS line that alternates between your music app and the zone you're in.
  - **Volume knob** with an LED ring: scroll it, or drag it up and down.
  - Three slim transport buttons; Play/Pause glows while music plays.
  - **Six body colors**: midnight, graphite, silver, crimson, emerald, royal.
  - **Display animations**: dolphin, dragon, fishing bobber, campfire, a random one per song, or **"What you're doing"**: campfire while resting, bobber while fishing, dragon in combat and a celebration on level up.
  - Optional **station row** (PvP, Quest, Dungeon, Raid, City, Inn) that lights up where you are. Stations with their own playlists follow in 0.6.0.
- **TA (traffic announcement)**: music turns down while the game talks to you, then comes back up.
  - Works with **Spoken** voice lines, WoW's text to speech, talking heads and cinematics (each can be switched off).
  - Adjustable music level, a "Test TA" button and `/azr ta`. The TA light on the radio blinks while it's active.
  - Other addons can use it too: `Azeradioth:Duck("MyAddon", true / false)`.
- **Every music app**: Apple Music, Amazon Music, TIDAL, Deezer, browsers and other apps that use Windows' media controls.
  - The helper follows the app that's playing, or the one you choose: Options > AddOns > Azeradioth > *Music app*, `/azr player <name>`, or the tray menu.
  - **Volume control for every app** (before: Spotify only).
  - The app's name is shown in the status line and on the radio.
- **Tray icon for the helper**: hover it for its status (WoW connected, what plays). Right-click for:
  - choosing the music app,
  - Azeradioth on GitHub,
  - Start with Windows (on/off),
  - Open log,
  - Restart, Quit,
  - Uninstall (asks first; removes the helper, its autostart and its exchange files).
  - The icon is grey while WoW isn't connected. Menus speak German on German Windows.
- Key binding and macro for the Car Radio.


### Changed
- **The volume slider makes sense now**: up is louder, it opens on whichever side of the button has room (above or below) and stays on screen, shows the level as a number, and reacts to the mouse wheel.
- Volume changes show right away instead of waiting for the music app.
- The helper puts a lowered volume back when WoW closes.

### Notes
- The volume of an app can only be read and changed after it has played for a moment (that's when Windows creates its volume entry).
- Spotify: *Settings > Display > Show desktop overlay when using media keys* has to be on, or Spotify doesn't tell Windows what plays.

## 0.4.0 - Azeradioth: the new engine

CozyTunes is now **Azeradioth**. Delete the old `CozyTunes` addon folder; the new helper retires the old one by itself.

### Added
- **Cover art** next to the song.
- **Progress bar**: click it to jump anywhere in the song. Optional time display.
- **Shuffle** and **volume** buttons (volume: click for a slider, or use the mouse wheel on the speaker).
- **Repeat** via `/azr repeat` and key bindings for shuffle and volume up/down.
- **Real text**: titles and artists are now proper WoW text, in WoW's own fonts (Friz Quadrata, Arial Narrow, Morpheus, Skurri) and any size.
- **Share what you listen to**: `/azr np` posts "Now playing: Title - Artist" to your group, raid, guild or say.
- **Long titles scroll** instead of being cut off.
- **Animated "playing" bars** drawn in game.
- **Class color** theme.
- **Hide while nothing plays** option.
- New macros: Shuffle and Share the song.

### Changed
- **No more freezing**: a new connection between helper and addon (each file is used once per session), so the player keeps updating however long you play.
- The helper is rewritten in Rust and reads your music app through Windows' media controls: it works with Spotify and, for play/pause/skip, with most other players.
- WoW Forever's window is found directly (no more guessing by title).
- Chat announcements are now real chat text.
- Slash command is now `/azr` (or `/azeradioth`).

### Notes
- The helper creates its connection files the first time WoW starts with it; if the player says so, type `/reload` once.

---

*Versions below were released as CozyTunes.*

## 0.3.1

### Changed
- The pixel mark in the bottom-left corner is now almost invisible:
  - It only appears for a split second after you press a button, and is gone the rest of the time.
  - It uses very dark grays instead of bright colors, and is smaller (18x3 pixels).
  - It always sits in the exact bottom-left corner of the game image, at every resolution, UI scale and window size.
- Button presses are recognized reliably even with changed brightness or gamma settings (the mark carries its own reference shades).

## 0.3.0 - Chat integration

### Added
- **Chat tab bar layout**: Previous, Play/Pause and Next plus the current song sit right next to your chat tabs, with no extra window. Fades together with the chat tabs (optional).
- **Song announcements in chat** (experimental): `[CozyTunes] Now playing: Title - Artist` whenever a new song starts. The song is drawn in WoW's chat font (Arial Narrow) with a chat-style shadow, so it looks like normal chat text.
  - Choose the chat window and the song color (white, gold, theme title, theme accent).
  - `/ctunes announce` toggles it, "Test announcement" in the settings shows a sample.
- New font option "WoW chat (Arial Narrow)" for every layout. Falls back to a condensed Arial when Arial Narrow is not installed.
- `/ctunes debug` shows what the addon receives from the helper (useful for bug reports).

### Changed
- The settings page scrolls (mouse wheel) to make room for the new chat options.

### Known limitations
- Song names in chat are images: they can't be copied or linked to other players.
- Older chat lines may change after 20 further songs (the images are reused).

## 0.2.0 - The polish update

### Added
- **Three layouts**: *Card* (compact, two lines), *Bar* (one slim line) and *Text only* (just the song, no frame, fits right into your UI).
- **11 themes**: Cozy, Azeroth (WoW tooltip look), Parchment, Midnight Glass, Catppuccin Mocha, Rose Pine, Tokyo Night, Dracula, Nord, Elwynn and Minimal.
- **Custom theme**: pick your own background, border, title, artist and accent colors.
- **Border styles**: thin line, WoW tooltip or none.
- **Fonts**: Segoe UI, Bahnschrift, Georgia, Palatino, Trebuchet or Consolas (applies after /reload).
- **Settings in the game menu**: Options > AddOns > CozyTunes, the AddOns button on the minimap, `/ctunes config` or right-click the player.
- **Action bar macros**: drag Play/Pause, Previous, Next and Show/Hide straight from the settings onto your bars (`/ctunes macros` creates them all).
- Scale, width per layout, background opacity.
- Buttons only on mouseover, fade out until mouseover (with adjustable idle opacity), hide in combat.
- Left-click the player to play/pause, mouse wheel to skip tracks, right-click for settings.
- Animated "now playing" icon, text shadow, soft fade for long titles.
- New slash commands: `/ctunes config`, `/ctunes layout card|bar|text`, `/ctunes theme <name>`, `/ctunes macros`.

### Changed
- The player is much smaller by default.
- The helper now sends white text and icons, so all colors, sizes and layouts change instantly in-game.
- The helper only writes an image when something changed, which means far less disk activity.
- Helper is now 92 KB (was 350 KB).

## 0.1.2

### Fixed
- Card no longer flickers every second (the previous image stays visible while the next one loads).
- Spotify Desktop was not detected on newer Spotify versions, so the card showed "Spotify is not running" and the buttons fell back to Windows media keys. Detection no longer depends on Spotify's window type.

### Changed
- The helper log now lists Spotify's windows when Spotify cannot be found.

## 0.1.1

### Fixed
- Helper did not detect the WoW Forever window on some systems, so the card stayed on "waiting for the Helper".
  - Detects the game window in more ways (window class and title).
  - Remembers the addon folder when you start the Helper from `Interface\AddOns\CozyTunes\Helper`, so it works even when Windows does not reveal the game's install path.

### Added
- Helper log file at `%LOCALAPPDATA%\CozyTunes\helper.log` for troubleshooting.
- The chat hint for a missing Helper now points to the log file.

## 0.1.0 (first release)

### Added
- Now-playing card in-game: track title, artist and play/pause state from Spotify Desktop, updated every second.
- Playback controls on the card: Previous, Play/Pause, Next.
- Key bindings (Options > Key Bindings > AddOns > CozyTunes): Play/Pause, Next, Previous, Show/Hide card.
- Slash commands: `/ctunes` (toggle), `lock`, `unlock`, `scale <0.5-2>`, `reset`, `play`, `next`, `prev`, `status`, `help`.
- Movable, lockable and scalable card; position is saved per account.
- CozyTunes Helper for Windows (separate download):
  - Installs itself on first start and then starts with Windows automatically.
  - Sleeps until WoW Forever runs with CozyTunes enabled, uses almost no resources.
  - Updates itself when a newer helper ships with the addon.
  - `CozyTunesHelper.exe --uninstall` removes it again.
- Login hint in chat when the Helper is missing or not running.

### Known limitations
- Windows only, Spotify Desktop only (no web player).
- No cover art and no progress bar yet (Spotify's window title only shows artist and title).
- Controls only work while WoW is the active window, in windowed or borderless fullscreen mode.
- A tiny 16x4 pixel mark sits in the bottom-left corner of the screen; the Helper reads it to receive button presses.
