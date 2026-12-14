//! The Azeradioth link protocol (see docs/PROTOCOL.md). Platform independent and unit tested.

use std::sync::OnceLock;

pub const FRAMES: usize = 12000;
pub const RECORDS: usize = 800;
pub const RECORD_FIELDS: usize = 9;
pub const CHARS: usize = 12000;
pub const COVERS: usize = 300;
pub const COVER_PX: u32 = 128;
pub const POOL_TAG: &str = "azeradioth-pool v1 12000 800 12000 300";

pub const PLACEHOLDER: (u16, u16) = (1, 1);
pub const SENTINEL: (u16, u16) = (1, 2);

pub const MAX_TITLE: usize = 60;
pub const MAX_ARTIST: usize = 40;
pub const MAX_APP: usize = 20;

pub mod flags {
    pub const PLAYING: u16 = 1;
    pub const SHUFFLE: u16 = 2;
    pub const APP_FOUND: u16 = 4;
    pub const HAS_TRACK: u16 = 8;
    pub const REPEAT_TRACK: u16 = 16;
    pub const REPEAT_LIST: u16 = 32;
    pub const HAS_COVER: u16 = 64;
    /// Bits 7-9: the chosen player (players::KINDS index).
    pub const PREF_SHIFT: u16 = 7;
    pub const DUCKED: u16 = 1024;
}

pub mod cmd {
    pub const PLAY_PAUSE: u8 = 1;
    pub const NEXT: u8 = 2;
    pub const PREV: u8 = 3;
    pub const SEEK: u8 = 4;
    pub const SHUFFLE: u8 = 5;
    pub const VOLUME: u8 = 6;
    pub const REPEAT: u8 = 7;
    /// arg: players::KINDS index (0 = automatic)
    pub const PLAYER: u8 = 8;
    /// arg: music level in percent while something speaks; 100 = back to normal.
    /// Expires after a few seconds unless repeated.
    pub const DUCK: u8 = 9;
}

/// Value -> picture size. Must match Link.lua.
pub fn sizes() -> &'static [(u16, u16)] {
    static TABLE: OnceLock<Vec<(u16, u16)>> = OnceLock::new();
    TABLE.get_or_init(|| {
        let mut v = Vec::new();
        for w in 1u16..=128 {
            for h in 1u16..=64 {
                if w == 6 || h == 6 || w * h == 6 || (w, h) == PLACEHOLDER || (w, h) == SENTINEL {
                    continue;
                }
                v.push((w, h));
            }
        }
        v.sort_by_key(|&(w, h)| (w as u32 * h as u32, h, w));
        v.truncate(4096);
        v
    })
}

pub fn size_of(value: u16) -> (u16, u16) {
    sizes()[value.min(4095) as usize]
}

#[cfg_attr(not(test), allow(dead_code))]
pub fn value_of(w: u16, h: u16) -> Option<u16> {
    sizes().iter().position(|&s| s == (w, h)).map(|i| i as u16)
}

/// An empty, fully transparent 32-bit TGA (bottom-left origin) of the given size.
pub fn blank_tga(w: u16, h: u16) -> Vec<u8> {
    let mut out = tga_header(w, h);
    out.resize(18 + w as usize * h as usize * 4, 0);
    out
}

pub fn tga_header(w: u16, h: u16) -> Vec<u8> {
    let mut hd = vec![0u8; 18];
    hd[2] = 2;
    hd[12..14].copy_from_slice(&w.to_le_bytes());
    hd[14..16].copy_from_slice(&h.to_le_bytes());
    hd[16] = 32;
    hd[17] = 8;
    hd
}

/// A TGA from top-down BGRA rows.
pub fn image_tga(w: u16, h: u16, bgra_top_down: &[u8]) -> Vec<u8> {
    let mut out = tga_header(w, h);
    let row = w as usize * 4;
    for y in (0..h as usize).rev() {
        out.extend_from_slice(&bgra_top_down[y * row..(y + 1) * row]);
    }
    out
}

pub fn number_tga(value: u16) -> Vec<u8> {
    let (w, h) = size_of(value);
    blank_tga(w, h)
}

/// Common characters above U+3900, as values 4000.. (must match Link.lua).
pub const EXTRA: [char; 16] = [
    '\u{2013}', '\u{2014}', '\u{2018}', '\u{2019}', '\u{201C}', '\u{201D}', '\u{2026}', '\u{2022}',
    '\u{2122}', '\u{266A}', '\u{2605}', '\u{20AC}', '\u{2032}', '\u{2033}', '\u{2665}', '\u{2192}',
];

/// One character -> one value.
pub fn char_value(c: char) -> u16 {
    let cp = c as u32;
    if (32..=126).contains(&cp) {
        (cp - 31) as u16
    } else if (32..3900).contains(&cp) {
        (cp + 100) as u16
    } else if let Some(i) = EXTRA.iter().position(|&e| e == c) {
        4000 + i as u16
    } else {
        ('?' as u16) - 31
    }
}

#[cfg_attr(not(test), allow(dead_code))]
pub fn char_of(value: u16) -> Option<char> {
    match value {
        0 => None,
        1..=95 => char::from_u32(value as u32 + 31),
        100..=3999 => char::from_u32(value as u32 - 100),
        4000..=4015 => Some(EXTRA[(value - 4000) as usize]),
        _ => Some('?'),
    }
}

fn clip(s: &str, max: usize) -> String {
    let t: String = s.chars().filter(|c| !c.is_control()).collect();
    let t = t.trim();
    if t.chars().count() <= max {
        t.to_string()
    } else {
        let mut o: String = t.chars().take(max - 1).collect();
        o = o.trim_end().to_string();
        o.push('\u{2026}');
        o
    }
}

/// Title, separator, artist, separator, app name as values.
pub fn text_values(title: &str, artist: &str, app: &str) -> Vec<u16> {
    let mut v: Vec<u16> = clip(title, MAX_TITLE).chars().map(char_value).collect();
    v.push(0);
    v.extend(clip(artist, MAX_ARTIST).chars().map(char_value));
    v.push(0);
    v.extend(clip(app, MAX_APP).chars().map(char_value));
    v
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Record {
    pub flags: u16,
    pub volume: u16,
    pub position: u16,
    pub duration: u16,
    pub timestamp: u16,
    pub text_start: usize,
    pub text_len: usize,
    pub cover: u16,
}

pub fn record_fields(r: &Record, nonce: u16) -> [u16; RECORD_FIELDS] {
    let mut f = [0u16; RECORD_FIELDS];
    f[0] = r.flags & 4095;
    f[1] = r.volume.min(4095);
    f[2] = r.position.min(4095);
    f[3] = r.duration.min(4095);
    f[4] = r.timestamp % 4096;
    f[5] = (r.text_start % 4096) as u16;
    f[6] = ((r.text_start / 4096) * 256 + r.text_len.min(255)) as u16;
    f[7] = r.cover.min(4095);
    f[8] = checksum(&f[..8], nonce);
    f
}

pub fn checksum(fields: &[u16], nonce: u16) -> u16 {
    let s: u32 = fields.iter().enumerate().map(|(i, &v)| v as u32 * (i as u32 + 3)).sum::<u32>()
        + nonce as u32 * 7;
    (s % 4096) as u16
}

pub fn frame_value(nonce: u16, records_written: usize) -> u16 {
    ((nonce & 63) << 6) | (records_written & 63) as u16
}

// ---------------------------------------------------------------- strip

pub fn crc8(data: &[u8]) -> u8 {
    let mut crc = 0u8;
    for &b in data {
        crc ^= b;
        for _ in 0..8 {
            crc = if crc & 0x80 != 0 { (crc << 1) ^ 0x07 } else { crc << 1 };
        }
    }
    crc
}

/// Message bytes -> 3-bit cell values (without the two reference cells). Used by tests
/// and mirrors Strip.lua.
#[cfg_attr(not(test), allow(dead_code))]
pub fn encode_message(seq: u8, payload: &[u8]) -> Vec<u8> {
    let mut bytes = vec![payload.len() as u8, seq];
    bytes.extend_from_slice(payload);
    bytes.push(crc8(&bytes));
    let mut cells = Vec::new();
    let (mut acc, mut nbits) = (0u32, 0u32);
    for b in bytes {
        acc = (acc << 8) | b as u32;
        nbits += 8;
        while nbits >= 3 {
            nbits -= 3;
            cells.push(((acc >> nbits) & 7) as u8);
        }
    }
    if nbits > 0 {
        cells.push(((acc << (3 - nbits)) & 7) as u8);
    }
    cells
}

#[derive(Debug, PartialEq, Eq)]
pub struct Message {
    pub seq: u8,
    pub crc: u8,
    pub payload: Vec<u8>,
}

/// 3-bit cell values (after the reference cells) -> message, if complete and valid.
pub fn decode_message(cells: &[u8]) -> Option<Message> {
    let mut bytes = Vec::new();
    let (mut acc, mut nbits) = (0u32, 0u32);
    for &c in cells {
        acc = (acc << 3) | (c as u32 & 7);
        nbits += 3;
        if nbits >= 8 {
            nbits -= 8;
            bytes.push(((acc >> nbits) & 0xff) as u8);
            acc &= (1 << nbits) - 1;
            if let Some(&len) = bytes.first() {
                if bytes.len() == len as usize + 3 {
                    break;
                }
            }
        }
    }
    let len = *bytes.first()? as usize;
    if len == 0 || len > 32 || bytes.len() < len + 3 {
        return None;
    }
    let body = &bytes[..len + 2];
    let crc = bytes[len + 2];
    if crc8(body) != crc {
        return None;
    }
    Some(Message { seq: bytes[1], crc, payload: bytes[2..len + 2].to_vec() })
}

#[derive(Debug, PartialEq, Eq, Clone, Copy)]
pub struct Cursors {
    pub nonce: u16,
    pub frame: usize,
    pub record: usize,
}

#[derive(Debug, PartialEq, Eq)]
pub enum Request {
    Hello(Cursors),
    Command(Cursors, u8, u16),
}

pub fn parse_request(p: &[u8]) -> Option<Request> {
    let be = |i: usize| ((p[i] as u16) << 8) | p[i + 1] as u16;
    if p.len() < 7 {
        return None;
    }
    let c = Cursors { nonce: be(1), frame: be(3) as usize, record: be(5) as usize };
    match p[0] {
        1 => Some(Request::Hello(c)),
        2 if p.len() >= 10 => Some(Request::Command(c, p[7], be(8))),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn table_is_unique_and_small_first() {
        let t = sizes();
        assert_eq!(t.len(), 4096);
        let mut u = t.to_vec();
        u.sort();
        u.dedup();
        assert_eq!(u.len(), 4096);
        assert!(!t.contains(&PLACEHOLDER) && !t.contains(&SENTINEL));
        assert!(t.iter().all(|&(w, h)| w != 6 && h != 6 && w * h != 6));
        assert_eq!(t[0], (2, 1));
        for v in [0u16, 1, 95, 1000, 4095] {
            let (w, h) = size_of(v);
            assert_eq!(value_of(w, h), Some(v));
        }
        let (w, h) = size_of(95);
        assert!(w as u32 * h as u32 <= 40, "ASCII stays tiny");
    }

    #[test]
    fn text_roundtrip() {
        let v = text_values("Café del Mar – Ñandú", "Björk", "Apple Music");
        let s: String = v.iter().map(|&x| char_of(x).unwrap_or('|')).collect();
        assert_eq!(s, "Café del Mar – Ñandú|Björk|Apple Music");
        assert_eq!(char_of(char_value('😀')), Some('?'));
    }

    #[test]
    fn long_text_is_clipped() {
        let v = text_values(&"x".repeat(200), "y", "z");
        assert_eq!(v.iter().position(|&x| x == 0), Some(MAX_TITLE));
    }

    #[test]
    fn message_roundtrip() {
        let payload = [2u8, 0x0a, 0xbc, 0, 42, 0, 7, cmd::SEEK, 0, 95];
        let cells = encode_message(9, &payload);
        let m = decode_message(&cells).unwrap();
        assert_eq!(m.seq, 9);
        assert_eq!(m.payload, payload);
        match parse_request(&m.payload).unwrap() {
            Request::Command(c, k, a) => {
                assert_eq!((c.nonce, c.frame, c.record, k, a), (0x0abc, 42, 7, cmd::SEEK, 95));
            }
            _ => panic!(),
        }
        let mut bad = cells.clone();
        bad[5] ^= 1;
        assert!(decode_message(&bad).is_none());
        let mut padded = cells.clone();
        padded.extend([5, 5, 5, 0, 0]);
        assert!(decode_message(&padded).is_some());
    }

    #[test]
    fn record_checksum() {
        let r = Record { flags: 13, volume: 80, position: 61, duration: 200, timestamp: 4000,
                         text_start: 5000, text_len: 23, cover: 4 };
        let f = record_fields(&r, 1234);
        assert_eq!(f[5], 904);
        assert_eq!(f[6], 256 + 23);
        assert_eq!(f[8], checksum(&f[..8], 1234));
        assert_ne!(f[8], checksum(&f[..8], 1235));
    }

    #[test]
    fn tga_layout() {
        let t = number_tga(0);
        assert_eq!(t.len(), 18 + 2 * 4);
        assert_eq!(&t[12..16], &[2, 0, 1, 0]);
        let img = image_tga(2, 2, &[1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4]);
        assert_eq!(&img[18..22], &[3, 3, 3, 3], "bottom row first");
    }
}
