//! Writing the one-shot file pools the addon reads (see docs/PROTOCOL.md).

use crate::proto::{self, Cursors, Record};
use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

/// What the music app is doing right now.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct MediaState {
    pub app_found: bool,
    pub playing: bool,
    pub shuffle: bool,
    pub repeat: u8, // 0 off, 1 track, 2 list
    pub volume: Option<u8>,
    pub position: f64, // seconds
    pub duration: f64,
    pub title: String,
    pub artist: String,
    pub app: String, // display name of the music app
    pub pref: u8,    // the chosen player (players::KINDS index)
    pub ducked: bool,
}

impl MediaState {
    pub fn track_key(&self) -> String {
        format!("{}\u{1}{}\u{1}{}", self.title, self.artist, self.app)
    }
}

pub fn write_atomic(path: &Path, data: &[u8]) -> io::Result<()> {
    let tmp = path.with_extension("tmp");
    fs::write(&tmp, data)?;
    let mut last = Ok(());
    for _ in 0..5 {
        last = fs::rename(&tmp, path);
        if last.is_ok() {
            return Ok(());
        }
        std::thread::sleep(Duration::from_millis(5)); // WoW may be reading the old file
    }
    let _ = fs::remove_file(&tmp);
    last
}

pub fn unix_now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

pub fn frame_path(dir: &Path, i: usize) -> PathBuf { dir.join(format!("f{:05}.tga", i)) }
pub fn record_path(dir: &Path, i: usize, f: usize) -> PathBuf { dir.join(format!("r{:03}_{}.tga", i, f)) }
pub fn char_path(dir: &Path, i: usize) -> PathBuf { dir.join(format!("c{:05}.tga", i)) }
pub fn cover_path(dir: &Path, i: usize) -> PathBuf { dir.join(format!("cv{:03}.tga", i)) }

/// Are the pools there, in this layout?
pub fn pools_ready(dir: &Path) -> bool {
    fs::read_to_string(dir.join("pool.txt")).map(|s| s.trim() == proto::POOL_TAG).unwrap_or(false)
}

/// Create every pool file as a placeholder. Takes a few seconds; only needed once
/// (and again after the addon folder was replaced).
pub fn create_pools(dir: &Path) -> io::Result<()> {
    fs::create_dir_all(dir)?;
    let p = proto::blank_tga(proto::PLACEHOLDER.0, proto::PLACEHOLDER.1);
    for i in 0..proto::FRAMES { fs::write(frame_path(dir, i), &p)?; }
    for i in 0..proto::RECORDS {
        for f in 0..proto::RECORD_FIELDS { fs::write(record_path(dir, i, f), &p)?; }
    }
    for i in 0..proto::CHARS { fs::write(char_path(dir, i), &p)?; }
    for i in 0..proto::COVERS { fs::write(cover_path(dir, i), &p)?; }
    fs::write(dir.join("pool.txt"), proto::POOL_TAG)
}

const MAX_PACE: f64 = 0.4; // the addon reads at most one frame per 0.4 s
const BAND_AHEAD: usize = 30;

pub struct Link {
    pub dir: PathBuf,
    pub nonce: Option<u16>,
    pub records: usize,     // records written this session
    chars: usize,
    covers: usize,
    reported_frame: usize,
    reported_at: Instant,
    band_end: usize,        // frames written up to here (exclusive)
    value: u16,
    pub published: Option<MediaState>,
    published_at: Instant,
    last_track: String,
    text: (usize, usize),
    cover: u16,
}

impl Link {
    pub fn new(dir: PathBuf) -> Self {
        Link {
            dir, nonce: None, records: 0, chars: 0, covers: 0, reported_frame: 0,
            reported_at: Instant::now(), band_end: 0, value: 0, published: None,
            published_at: Instant::now(), last_track: String::new(), text: (0, 0), cover: 4095,
        }
    }

    /// A hello or heartbeat (or any message) from the addon. Returns true for a new session.
    pub fn on_cursors(&mut self, c: Cursors) -> bool {
        let new_session = self.nonce != Some(c.nonce);
        if new_session {
            self.nonce = Some(c.nonce);
            self.records = 0;
            self.chars = 0;
            self.covers = 0;
            self.band_end = c.frame;
            self.published = None;
            self.last_track.clear();
            self.text = (0, 0);
            self.cover = 4095;
        }
        self.records = self.records.max(c.record);
        self.reported_frame = c.frame;
        self.reported_at = Instant::now();
        if self.band_end < c.frame { self.band_end = c.frame; }
        new_session
    }

    /// Should this state be sent? (anything but the clock moving on)
    pub fn differs(&self, s: &MediaState) -> bool {
        let Some(p) = &self.published else { return true };
        if p.track_key() != s.track_key() || p.playing != s.playing || p.shuffle != s.shuffle
            || p.repeat != s.repeat || p.app_found != s.app_found || p.volume != s.volume
            || p.pref != s.pref || p.ducked != s.ducked
            || (p.duration - s.duration).abs() > 1.5
        {
            return true;
        }
        let expected = if p.playing { p.position + self.published_at.elapsed().as_secs_f64() } else { p.position };
        (expected - s.position).abs() > 2.5
    }

    /// Write a new record for `s` (with its text and cover, if the track changed).
    pub fn publish(&mut self, s: &MediaState, cover_bgra: Option<&[u8]>) -> io::Result<()> {
        let Some(nonce) = self.nonce else { return Ok(()) };
        if self.records >= proto::RECORDS { return Ok(()); }
        let key = s.track_key();
        if key != self.last_track {
            let empty = s.title.is_empty() && s.artist.is_empty() && s.app.is_empty();
            let vals = if empty { Vec::new() } else { proto::text_values(&s.title, &s.artist, &s.app) };
            if self.chars + vals.len() <= proto::CHARS {
                for (i, v) in vals.iter().enumerate() {
                    write_atomic(&char_path(&self.dir, self.chars + i), &proto::number_tga(*v))?;
                }
                self.text = (self.chars, vals.len());
                self.chars += vals.len();
            }
            self.cover = 4095;
            if let Some(px) = cover_bgra {
                if self.covers < proto::COVERS {
                    let n = proto::COVER_PX as u16;
                    write_atomic(&cover_path(&self.dir, self.covers), &proto::image_tga(n, n, px))?;
                    self.cover = self.covers as u16;
                    self.covers += 1;
                }
            }
            self.last_track = key;
        }
        let mut flags = 0;
        if s.playing { flags |= proto::flags::PLAYING; }
        if s.shuffle { flags |= proto::flags::SHUFFLE; }
        if s.app_found { flags |= proto::flags::APP_FOUND; }
        if self.text.1 > 0 { flags |= proto::flags::HAS_TRACK; }
        if s.repeat == 1 { flags |= proto::flags::REPEAT_TRACK; }
        if s.repeat == 2 { flags |= proto::flags::REPEAT_LIST; }
        if self.cover != 4095 { flags |= proto::flags::HAS_COVER; }
        flags |= ((s.pref as u16) & 7) << proto::flags::PREF_SHIFT;
        if s.ducked { flags |= proto::flags::DUCKED; }
        let rec = Record {
            flags,
            volume: s.volume.map(|v| v as u16).unwrap_or(4095),
            position: s.position.max(0.0).round() as u16,
            duration: s.duration.max(0.0).round() as u16,
            timestamp: (unix_now() % 4096) as u16,
            text_start: self.text.0,
            text_len: self.text.1,
            cover: self.cover,
        };
        for (f, v) in proto::record_fields(&rec, nonce).iter().enumerate() {
            write_atomic(&record_path(&self.dir, self.records, f), &proto::number_tga(*v))?;
        }
        self.records += 1;
        self.published = Some(s.clone());
        self.published_at = Instant::now();
        self.value = proto::frame_value(nonce, self.records);
        // every frame the addon may still read now points at the new record
        let end = self.band_end;
        for i in self.reported_frame..end.min(proto::FRAMES) {
            write_atomic(&frame_path(&self.dir, i), &proto::number_tga(self.value))?;
        }
        self.extend_band()
    }

    /// Keep frames ahead of the addon filled with the current value.
    pub fn extend_band(&mut self) -> io::Result<()> {
        let Some(nonce) = self.nonce else { return Ok(()) };
        if self.records == 0 { self.value = proto::frame_value(nonce, 0); }
        let ahead = (self.reported_at.elapsed().as_secs_f64() / MAX_PACE) as usize + BAND_AHEAD;
        let target = (self.reported_frame + ahead).min(proto::FRAMES);
        while self.band_end < target {
            write_atomic(&frame_path(&self.dir, self.band_end), &proto::number_tga(self.value))?;
            self.band_end += 1;
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn read_value(p: &Path) -> Option<u16> {
        let b = fs::read(p).ok()?;
        let w = u16::from_le_bytes([b[12], b[13]]);
        let h = u16::from_le_bytes([b[14], b[15]]);
        proto::value_of(w, h)
    }

    #[test]
    fn session_flow() {
        let dir = std::env::temp_dir().join(format!("azr-test-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        create_pools(&dir).unwrap();
        assert!(pools_ready(&dir));
        assert_eq!(read_value(&frame_path(&dir, 0)), None, "placeholder");

        let mut link = Link::new(dir.clone());
        assert!(link.on_cursors(Cursors { nonce: 777, frame: 0, record: 0 }));
        let s = MediaState { app_found: true, playing: true, volume: Some(70), position: 12.0,
            duration: 200.0, title: "Song".into(), artist: "Band".into(), app: "Spotify".into(), pref: 1,
            ..Default::default() };
        assert!(link.differs(&s));
        link.publish(&s, Some(&vec![9u8; (proto::COVER_PX * proto::COVER_PX * 4) as usize])).unwrap();
        assert!(!link.differs(&s));

        // what the addon sees
        let fv = read_value(&frame_path(&dir, 3)).unwrap();
        assert_eq!(fv >> 6, 777 & 63);
        assert_eq!(fv & 63, 1);
        let f: Vec<u16> = (0..9).map(|i| read_value(&record_path(&dir, 0, i)).unwrap()).collect();
        assert_eq!(f[8], proto::checksum(&f[..8], 777));
        assert_eq!(f[1], 70);
        let (start, len) = (f[5] as usize + (f[6] as usize >> 8) * 4096, f[6] as usize & 255);
        let text: String = (start..start + len)
            .map(|i| proto::char_of(read_value(&char_path(&dir, i)).unwrap()).unwrap_or('|')).collect();
        assert_eq!(text, "Song|Band|Spotify");
        assert_eq!((f[0] >> proto::flags::PREF_SHIFT) & 7, 1);
        assert_eq!(f[7], 0);
        assert!(fs::metadata(cover_path(&dir, 0)).unwrap().len() > 1000);

        // pause: new record, same text
        let mut p = s.clone();
        p.playing = false;
        assert!(link.differs(&p));
        link.publish(&p, None).unwrap();
        let f2: Vec<u16> = (0..9).map(|i| read_value(&record_path(&dir, 1, i)).unwrap()).collect();
        assert_eq!(f2[0] & proto::flags::PLAYING, 0);
        assert_eq!((f2[5], f2[6]), (f[5], f[6]));
        assert_eq!(read_value(&frame_path(&dir, 0)).unwrap() & 63, 2);

        // a new session (/reload) starts over
        assert!(link.on_cursors(Cursors { nonce: 778, frame: 0, record: 0 }));
        assert_eq!(link.records, 0);
        let _ = fs::remove_dir_all(&dir);
    }
}
