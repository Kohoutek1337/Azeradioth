//! The music app, through Windows' media controls (GSMTC) and its audio session.

use super::audio::AppVolume;
use crate::link::MediaState;
use crate::log::data_dir;
use crate::players;
use crate::proto::{self, cmd};
use std::sync::atomic::{AtomicU8, Ordering};
use std::time::{Duration, Instant};
use windows::core::Interface;
use windows::Graphics::Imaging::{
    BitmapAlphaMode, BitmapDecoder, BitmapInterpolationMode, BitmapPixelFormat, BitmapTransform, ColorManagementMode,
    ExifOrientationMode,
};
use windows::Media::Control::{
    GlobalSystemMediaTransportControlsSession as Session, GlobalSystemMediaTransportControlsSessionManager as Manager,
    GlobalSystemMediaTransportControlsSessionPlaybackStatus as Status,
};
use windows::Media::MediaPlaybackAutoRepeatMode;
use windows::Storage::Streams::{IRandomAccessStream, IRandomAccessStreamReference};
use windows::Win32::UI::Input::KeyboardAndMouse::{
    SendInput, INPUT, INPUT_0, INPUT_KEYBOARD, KEYBDINPUT, KEYEVENTF_EXTENDEDKEY, KEYEVENTF_KEYUP, VIRTUAL_KEY,
    VK_MEDIA_NEXT_TRACK, VK_MEDIA_PLAY_PAUSE, VK_MEDIA_PREV_TRACK,
};

pub struct Media {
    manager: Option<Manager>,
    volume: AppVolume,
    cover_key: String,
    pub cover: Option<Vec<u8>>,
    last_app: String,
    /// The app the helper follows right now (its media session id).
    current: String,
    /// Kinds (players::KINDS) of the apps that have a media session now.
    pub available: Vec<usize>,
    duck: Option<Duck>,
}

/// Music turned down while something speaks in the game.
struct Duck {
    app: String,
    base: u8,     // the volume to go back to
    now: f32,     // factor applied right now
    target: f32,  // factor to slide to (1.0 = back to normal)
    renewed: Instant,
}

/// The player chosen in the addon or the tray (players::KINDS index). Kept in player.txt.
pub static PREF: AtomicU8 = AtomicU8::new(0);

pub fn load_pref() {
    let v = std::fs::read_to_string(data_dir().join("player.txt")).ok().and_then(|s| s.trim().parse::<u8>().ok());
    PREF.store(v.filter(|&k| (k as usize) < players::KINDS.len()).unwrap_or(0), Ordering::Relaxed);
}

pub fn set_pref(k: u8) {
    let k = if (k as usize) < players::KINDS.len() { k } else { 0 };
    if PREF.swap(k, Ordering::Relaxed) != k {
        log!("player: {}", players::KINDS[k as usize]);
        let _ = std::fs::write(data_dir().join("player.txt"), k.to_string());
    }
}

const DUCK_EXPIRES: Duration = Duration::from_secs(12);
const DUCK_STEP: f32 = 0.06; // per tick (40 ms): about 0.6 s down, the same back up

const TICKS: f64 = 10_000_000.0; // 100 ns units per second

fn now_ticks() -> i64 {
    // DateTime.UniversalTime counts 100 ns since 1601-01-01
    let unix = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap_or_default();
    (unix.as_secs_f64() * TICKS) as i64 + 116_444_736_000_000_000
}

fn decode_cover(r: &IRandomAccessStreamReference) -> windows::core::Result<Vec<u8>> {
    let stream: IRandomAccessStream = r.OpenReadAsync()?.get()?.cast()?;
    let decoder = BitmapDecoder::CreateAsync(&stream)?.get()?;
    let t = BitmapTransform::new()?;
    t.SetScaledWidth(proto::COVER_PX)?;
    t.SetScaledHeight(proto::COVER_PX)?;
    t.SetInterpolationMode(BitmapInterpolationMode::Fant)?;
    let px = decoder
        .GetPixelDataTransformedAsync(
            BitmapPixelFormat::Bgra8,
            BitmapAlphaMode::Straight,
            &t,
            ExifOrientationMode::RespectExifOrientation,
            ColorManagementMode::DoNotColorManage,
        )?
        .get()?;
    let data = px.DetachPixelData()?;
    let mut v = data.to_vec();
    for a in v.iter_mut().skip(3).step_by(4) {
        *a = 255; // covers are opaque
    }
    Ok(v)
}

impl Media {
    pub fn new() -> Media {
        Media {
            manager: None, volume: AppVolume::new(), cover_key: String::new(), cover: None, last_app: String::new(),
            current: String::new(), available: Vec::new(), duck: None,
        }
    }

    /// Which media session to follow: the chosen player if it is open; otherwise the one that
    /// plays (staying with the current one while it plays), then the current one, then Spotify,
    /// then whatever Windows calls current.
    fn session(&mut self) -> Option<Session> {
        if self.manager.is_none() {
            self.manager = Manager::RequestAsync().ok().and_then(|op| op.get().ok());
        }
        let m = self.manager.as_ref()?;
        let mut all: Vec<(Session, String, bool)> = Vec::new();
        if let Ok(list) = m.GetSessions() {
            for s in list {
                let id = s.SourceAppUserModelId().map(|h| h.to_string()).unwrap_or_default();
                let playing = s
                    .GetPlaybackInfo()
                    .and_then(|i| i.PlaybackStatus())
                    .map(|x| x == Status::Playing)
                    .unwrap_or(false);
                all.push((s, id, playing));
            }
        }
        let mut kinds: Vec<usize> = all.iter().map(|a| players::kind_of(&a.1)).filter(|&k| k != 0).collect();
        kinds.sort_unstable();
        kinds.dedup();
        self.available = kinds;

        let pref = PREF.load(Ordering::Relaxed) as usize;
        let pick = |f: &dyn Fn(&(Session, String, bool)) -> bool| all.iter().position(f);
        let idx = (pref != players::AUTO)
            .then(|| {
                pick(&|a| players::kind_of(&a.1) == pref && a.2).or_else(|| pick(&|a| players::kind_of(&a.1) == pref))
            })
            .flatten()
            .or_else(|| pick(&|a| a.2 && a.1 == self.current))
            .or_else(|| pick(&|a| a.2))
            .or_else(|| pick(&|a| a.1 == self.current))
            .or_else(|| pick(&|a| players::kind_of(&a.1) == 1));
        match idx {
            Some(i) => {
                let (s, id, _) = all.swap_remove(i);
                self.current = id;
                Some(s)
            }
            None => {
                let s = m.GetCurrentSession().ok()?;
                self.current = s.SourceAppUserModelId().map(|h| h.to_string()).unwrap_or_default();
                Some(s)
            }
        }
    }

    pub fn read(&mut self) -> MediaState {
        let mut st = MediaState::default();
        st.pref = PREF.load(Ordering::Relaxed);
        let Some(s) = self.session() else {
            self.cover = None;
            self.cover_key.clear();
            return st;
        };
        st.app_found = true;
        let app = self.current.clone();
        if app != self.last_app {
            log!("music app: {} ({})", app, players::display_name(&app));
            if let Some(d) = self.duck.take() {
                self.volume.set(&d.app, d.base); // the ducked app is no longer the one we follow
            }
            self.last_app = app.clone();
        }
        st.app = players::display_name(&app);
        let mut thumb = None;
        if let Ok(p) = s.TryGetMediaPropertiesAsync().and_then(|op| op.get()) {
            st.title = p.Title().map(|h| h.to_string()).unwrap_or_default();
            st.artist = p.Artist().map(|h| h.to_string()).unwrap_or_default();
            thumb = p.Thumbnail().ok();
        }
        if let Ok(info) = s.GetPlaybackInfo() {
            st.playing = info.PlaybackStatus().map(|x| x == Status::Playing).unwrap_or(false);
            st.shuffle = info.IsShuffleActive().and_then(|r| r.Value()).unwrap_or(false);
            st.repeat = match info.AutoRepeatMode().and_then(|r| r.Value()) {
                Ok(MediaPlaybackAutoRepeatMode::Track) => 1,
                Ok(MediaPlaybackAutoRepeatMode::List) => 2,
                _ => 0,
            };
        }
        if let Ok(t) = s.GetTimelineProperties() {
            let pos = t.Position().map(|x| x.Duration).unwrap_or(0) as f64 / TICKS;
            let end = t.EndTime().map(|x| x.Duration).unwrap_or(0) as f64 / TICKS;
            let updated = t.LastUpdatedTime().map(|x| x.UniversalTime).unwrap_or(0);
            let mut live = pos;
            if st.playing && updated > 0 {
                live += ((now_ticks() - updated) as f64 / TICKS).max(0.0);
            }
            st.duration = end.max(0.0);
            st.position = if end > 0.0 { live.min(end) } else { live };
        }
        st.volume = self.volume.get(&app);
        if let Some(d) = &self.duck {
            st.volume = Some(d.base);
            st.ducked = true;
        }
        let key = st.track_key();
        if key != self.cover_key {
            self.cover_key = key;
            self.cover = thumb.as_ref().and_then(|t| decode_cover(t).ok());
        }
        st
    }

    pub fn command(&mut self, k: u8, arg: u16) {
        log!("command {} {}", k, arg);
        match k {
            cmd::PLAYER => return set_pref(arg.min(255) as u8),
            cmd::DUCK => return self.duck(arg),
            _ => {}
        }
        let Some(s) = self.session() else {
            let vk = match k {
                cmd::PLAY_PAUSE => VK_MEDIA_PLAY_PAUSE,
                cmd::NEXT => VK_MEDIA_NEXT_TRACK,
                cmd::PREV => VK_MEDIA_PREV_TRACK,
                _ => return,
            };
            press(vk);
            return;
        };
        let r = match k {
            cmd::PLAY_PAUSE => s.TryTogglePlayPauseAsync().and_then(|o| o.get()),
            cmd::NEXT => s.TrySkipNextAsync().and_then(|o| o.get()),
            cmd::PREV => s.TrySkipPreviousAsync().and_then(|o| o.get()),
            cmd::SEEK => s.TryChangePlaybackPositionAsync(arg as i64 * TICKS as i64).and_then(|o| o.get()),
            cmd::SHUFFLE => {
                let on = s.GetPlaybackInfo().and_then(|i| i.IsShuffleActive()).and_then(|r| r.Value()).unwrap_or(false);
                s.TryChangeShuffleActiveAsync(!on).and_then(|o| o.get())
            }
            cmd::REPEAT => {
                let cur = s.GetPlaybackInfo().and_then(|i| i.AutoRepeatMode()).and_then(|r| r.Value());
                let next = match cur {
                    Ok(MediaPlaybackAutoRepeatMode::None) => MediaPlaybackAutoRepeatMode::List,
                    Ok(MediaPlaybackAutoRepeatMode::List) => MediaPlaybackAutoRepeatMode::Track,
                    _ => MediaPlaybackAutoRepeatMode::None,
                };
                s.TryChangeAutoRepeatModeAsync(next).and_then(|o| o.get())
            }
            cmd::VOLUME => {
                let v = arg.min(100) as u8;
                match &mut self.duck {
                    Some(d) if d.app == self.current => {
                        d.base = v;
                        let level = v as f32 / 100.0 * d.now;
                        self.volume.set_level(&self.current, level);
                    }
                    _ => self.volume.set(&self.current.clone(), v),
                }
                Ok(true)
            }
            _ => Ok(false),
        };
        if !matches!(r, Ok(true)) {
            log!("command {} not accepted by the music app ({:?})", k, r);
        }
    }
}

impl Media {
    /// Turn the music down to `percent` while something speaks; 100 = back to normal.
    fn duck(&mut self, percent: u16) {
        if percent >= 100 {
            if let Some(d) = &mut self.duck {
                d.target = 1.0;
            }
            return;
        }
        let target = percent as f32 / 100.0;
        if let Some(d) = &mut self.duck {
            d.target = target;
            d.renewed = Instant::now();
            return;
        }
        if self.current.is_empty() {
            let _ = self.session();
        }
        let app = self.current.clone();
        let Some(base) = self.volume.get(&app) else { return };
        log!("ducking {} from {}% to {}%", app, base, percent);
        self.duck = Some(Duck { app, base, now: 1.0, target, renewed: Instant::now() });
    }

    /// Slide a ducked volume towards its target; call every tick.
    pub fn tick(&mut self) {
        let Some(d) = &mut self.duck else { return };
        if d.target < 1.0 && d.renewed.elapsed() > DUCK_EXPIRES {
            d.target = 1.0; // the game stopped asking: never leave the music down
        }
        if (d.now - d.target).abs() < 0.001 && d.target < 1.0 {
            return;
        }
        d.now = if d.now < d.target { (d.now + DUCK_STEP).min(d.target) } else { (d.now - DUCK_STEP).max(d.target) };
        let (app, level) = (d.app.clone(), d.base as f32 / 100.0 * d.now);
        let done = d.now >= 1.0;
        let base = d.base;
        if done {
            self.duck = None;
            self.volume.set(&app, base);
        } else {
            self.volume.set_level(&app, level);
        }
    }

    /// Put a ducked volume back right away (WoW closed, the helper stops).
    pub fn unduck_now(&mut self) {
        if let Some(d) = self.duck.take() {
            self.volume.set(&d.app, d.base);
            log!("volume back to {}%", d.base);
        }
    }
}

fn press(vk: VIRTUAL_KEY) {
    let key = |flags| INPUT {
        r#type: INPUT_KEYBOARD,
        Anonymous: INPUT_0 { ki: KEYBDINPUT { wVk: vk, dwFlags: flags, ..Default::default() } },
    };
    let inputs = [key(KEYEVENTF_EXTENDEDKEY), key(KEYEVENTF_EXTENDEDKEY | KEYEVENTF_KEYUP)];
    unsafe {
        SendInput(&inputs, std::mem::size_of::<INPUT>() as i32);
    }
}
