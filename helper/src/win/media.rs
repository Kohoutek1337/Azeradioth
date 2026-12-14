//! The music app, through Windows' media controls (GSMTC) and its audio session.

use super::audio::AppVolume;
use crate::link::MediaState;
use crate::log;
use crate::proto::{self, cmd};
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
}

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
        Media { manager: None, volume: AppVolume::new(), cover_key: String::new(), cover: None, last_app: String::new() }
    }

    fn session(&mut self) -> Option<Session> {
        if self.manager.is_none() {
            self.manager = Manager::RequestAsync().ok().and_then(|op| op.get().ok());
        }
        let m = self.manager.as_ref()?;
        if let Ok(list) = m.GetSessions() {
            for s in list {
                let id = s.SourceAppUserModelId().map(|h| h.to_string().to_lowercase()).unwrap_or_default();
                if id.contains("spotify") {
                    return Some(s);
                }
            }
        }
        m.GetCurrentSession().ok()
    }

    pub fn read(&mut self) -> MediaState {
        let mut st = MediaState::default();
        let Some(s) = self.session() else {
            self.cover = None;
            self.cover_key.clear();
            return st;
        };
        st.app_found = true;
        let app = s.SourceAppUserModelId().map(|h| h.to_string()).unwrap_or_default();
        if app != self.last_app {
            log!("music app: {}", app);
            self.last_app = app.clone();
        }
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
        if app.to_lowercase().contains("spotify") {
            st.volume = self.volume.get("spotify.exe");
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
                self.volume.set("spotify.exe", arg.min(100) as u8);
                Ok(true)
            }
            _ => Ok(false),
        };
        if !matches!(r, Ok(true)) {
            log!("command {} not accepted by the music app ({:?})", k, r);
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
