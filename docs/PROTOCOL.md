# Azeradioth link protocol (v1)

WoW addons can't talk to other programs. Azeradioth uses two one-way channels.

## Facts this is built on

- WoW only finds files that exist when the game starts (or at `/reload`).
- WoW reads each file **once** and keeps its copy until the next `/reload`. A file must
  therefore be written before the addon reads it and never be reused in the same session.
- A texture with **one anchor and no size** takes the pixel size of its file. The addon
  can't read pixels, but it can read that size. Reading works on shown textures (alpha 0
  is fine) and takes about 0.1 s.
- Every texture is a 32-bit uncompressed TGA with a bottom-left origin.

## Numbers as picture sizes

A number `v` (0..4095) travels as an empty, fully transparent picture of size `(w, h)`.
Both sides build the same table:

1. all pairs `w = 1..128`, `h = 1..64`
2. without any pair where `w == 6`, `h == 6` or `w * h == 6` (WoW misreads 6-pixel shapes)
3. without `(1, 1)` (= *not written yet*, the placeholder) and `(1, 2)` (= *sentinel*)
4. sorted by `w * h`, then `h`, then `w`
5. value `v` is entry `v` (first 4096 entries)

Small values give tiny files, so common values (ASCII letters) cost ~100 bytes.

## Helper → addon: pools of one-shot files

All in `Interface\AddOns\Azeradioth\Live\`, created as `(1, 1)` placeholders by the helper
before the game starts (`pool.txt` records the layout).

| Pool | Files | What |
|---|---|---|
| frames | `f00000` .. `f11999` | one number each, read in order |
| records | `r000_0` .. `r799_8` | 9 numbers per record (state) |
| chars | `c00000` .. `c11999` | one character each |
| covers | `cv000` .. `cv299` | 128 x 128 cover pictures |

**Frame** value: `(nonce & 63) << 6 | (records written this session & 63)`.
The addon reads one frame every 1.5 s (every 0.4 s for 4 s after it sent a message).
When the record count in a frame differs from what it has read, it reads the new records
in order.

**Record** fields:

| # | Field |
|---|---|
| 0 | flags: 1 playing, 2 shuffle, 4 music app found, 8 has track, 16/32 repeat (1 track, 2 list), 64 has cover, 128..896 the chosen player × 128 (0 automatic, 1 Spotify, 2 Apple Music, 3 Amazon Music, 4 TIDAL, 5 Deezer, 6 browser), 1024 ducked (TA) |
| 1 | volume 0..100 of the music app (its volume before ducking), 4095 = unknown |
| 2 | position, seconds |
| 3 | duration, seconds |
| 4 | timestamp: helper's unix time % 4096 (position was valid then) |
| 5 | text start % 4096 |
| 6 | (text start / 4096) * 256 + text length |
| 7 | cover index, 4095 = none |
| 8 | checksum: (Σ field_i × (i + 3) for i = 0..7 + nonce × 7) % 4096 |

**Text**: `title`, separator, `artist`, separator, `app name` (since 0.5.0), as one char per file starting at `text start`.
Values: 0 separator; 1..95 = ASCII 32..126 (code − 31); 100..3999 = code point + 100
for code points below 3900; 4000..4015 = common punctuation (– — ‘ ’ “ ” … • ™ ♪ ★ € ′ ″ ♥ →);
anything else becomes `?`.

The helper always writes text and cover **before** the record, and the record **before**
the frames that point to it. It keeps a band of frames ahead of the addon's position
up to date, so the addon never reads a frame that is older than the newest record.

## Addon → helper: the pixel strip

A row of cells of 3 x 3 physical pixels in the exact bottom-left corner of the game image,
shown for 0.2 s per message. Very dark: cell 0 = low reference (10, 10, 10), cell 1 = high
reference (34, 34, 34); each further cell carries 3 bits (red = high bit), each channel
either the low or the high shade. Reading against the references makes it independent of
gamma and brightness.

Bytes, sent most significant bit first: `len, seq, payload[len], crc8` (CRC-8, polynomial
0x07, over `len, seq, payload`).

Payloads (numbers big-endian):

| Type | Payload |
|---|---|
| 1 hello / heartbeat | `1, nonce:2, frame cursor:2, record cursor:2` |
| 2 command | `2, nonce:2, frame cursor:2, record cursor:2, command:1, argument:2` |

Commands: 1 play/pause, 2 next, 3 previous, 4 seek (argument = seconds), 5 shuffle on/off,
6 volume (argument = 0..100), 7 repeat (cycle), 8 choose the player (argument = player number
as in the flags; kept by the helper in `player.txt`), 9 duck (argument = music level in percent
while the game talks, 100 = back to normal; the addon repeats it every 4 s and the helper goes
back to normal by itself 12 s after the last one).

The addon sends a hello at login and a heartbeat every 20 s, so the helper always knows
the nonce (new every session) and how far the addon has read.
