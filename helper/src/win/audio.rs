//! The volume of one app (its Windows audio session), like the Windows volume mixer.

use super::util::process_name;
use std::time::{Duration, Instant};
use windows::core::Interface;
use windows::Win32::Media::Audio::{
    eMultimedia, eRender, IAudioSessionControl2, IAudioSessionManager2, IMMDeviceEnumerator, ISimpleAudioVolume,
    MMDeviceEnumerator,
};
use windows::Win32::System::Com::{CoCreateInstance, CLSCTX_ALL};

pub struct AppVolume {
    cache: Vec<ISimpleAudioVolume>,
    cached_for: String,
    cached_at: Option<Instant>,
}

impl AppVolume {
    pub fn new() -> AppVolume {
        AppVolume { cache: Vec::new(), cached_for: String::new(), cached_at: None }
    }

    fn sessions(&mut self, exe: &str) -> &[ISimpleAudioVolume] {
        let fresh = self.cached_for == exe && self.cached_at.map(|t| t.elapsed() < Duration::from_secs(5)).unwrap_or(false);
        if !fresh {
            self.cache = unsafe { find(exe) }.unwrap_or_default();
            self.cached_for = exe.to_string();
            self.cached_at = Some(Instant::now());
        }
        &self.cache
    }

    pub fn get(&mut self, exe: &str) -> Option<u8> {
        let v = self.sessions(exe).first()?;
        let level = unsafe { v.GetMasterVolume() }.ok()?;
        Some((level * 100.0).round().clamp(0.0, 100.0) as u8)
    }

    pub fn set(&mut self, exe: &str, percent: u8) {
        let level = percent as f32 / 100.0;
        for v in self.sessions(exe) {
            unsafe {
                let _ = v.SetMasterVolume(level, std::ptr::null());
            }
        }
    }
}

unsafe fn find(exe: &str) -> windows::core::Result<Vec<ISimpleAudioVolume>> {
    let enumerator: IMMDeviceEnumerator = CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)?;
    let device = enumerator.GetDefaultAudioEndpoint(eRender, eMultimedia)?;
    let manager: IAudioSessionManager2 = device.Activate(CLSCTX_ALL, None)?;
    let list = manager.GetSessionEnumerator()?;
    let mut out = Vec::new();
    for i in 0..list.GetCount()? {
        let Ok(control) = list.GetSession(i) else { continue };
        let Ok(c2) = control.cast::<IAudioSessionControl2>() else { continue };
        let Ok(pid) = c2.GetProcessId() else { continue };
        if pid != 0 && process_name(pid) == exe {
            if let Ok(v) = control.cast::<ISimpleAudioVolume>() {
                out.push(v);
            }
        }
    }
    Ok(out)
}
