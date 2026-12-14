//! The volume of the music app (its Windows audio sessions), like the Windows volume mixer.
//! The app is found from its media session id: by package (Store apps), program name, or name.

use super::util::{from_wide, process_name};
use crate::players;
use std::time::{Duration, Instant};
use windows::core::{Interface, PWSTR};
use windows::Win32::Foundation::{CloseHandle, ERROR_SUCCESS};
use windows::Win32::Media::Audio::{
    eMultimedia, eRender, IAudioSessionControl2, IAudioSessionManager2, IMMDeviceEnumerator, ISimpleAudioVolume,
    MMDeviceEnumerator,
};
use windows::Win32::Storage::Packaging::Appx::GetPackageFamilyName;
use windows::Win32::System::Com::{CoCreateInstance, CLSCTX_ALL};
use windows::Win32::System::Threading::{OpenProcess, PROCESS_QUERY_LIMITED_INFORMATION};

pub struct AppVolume {
    cache: Vec<ISimpleAudioVolume>,
    cached_for: String,
    cached_at: Option<Instant>,
}

impl AppVolume {
    pub fn new() -> AppVolume {
        AppVolume { cache: Vec::new(), cached_for: String::new(), cached_at: None }
    }

    fn sessions(&mut self, aumid: &str) -> &[ISimpleAudioVolume] {
        let fresh = self.cached_for == aumid
            && self.cached_at.map(|t| t.elapsed() < Duration::from_secs(5)).unwrap_or(false)
            && !self.cache.is_empty();
        if !fresh {
            self.cache = unsafe { find(aumid) }.unwrap_or_default();
            self.cached_for = aumid.to_string();
            self.cached_at = Some(Instant::now());
        }
        &self.cache
    }

    /// Volume in percent, or None while the app has no audio session (it hasn't played yet).
    pub fn get(&mut self, aumid: &str) -> Option<u8> {
        let v = self.sessions(aumid).first()?;
        let level = unsafe { v.GetMasterVolume() }.ok()?;
        Some((level * 100.0).round().clamp(0.0, 100.0) as u8)
    }

    pub fn set_level(&mut self, aumid: &str, level: f32) {
        let level = level.clamp(0.0, 1.0);
        for v in self.sessions(aumid) {
            unsafe {
                let _ = v.SetMasterVolume(level, std::ptr::null());
            }
        }
    }

    pub fn set(&mut self, aumid: &str, percent: u8) {
        self.set_level(aumid, percent.min(100) as f32 / 100.0);
    }
}

fn package_family(pid: u32) -> Option<String> {
    unsafe {
        let h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid).ok()?;
        let mut buf = [0u16; 256];
        let mut len = buf.len() as u32;
        let r = GetPackageFamilyName(h, &mut len, PWSTR(buf.as_mut_ptr()));
        let _ = CloseHandle(h);
        (r == ERROR_SUCCESS).then(|| from_wide(&buf).to_lowercase())
    }
}

unsafe fn find(aumid: &str) -> windows::core::Result<Vec<ISimpleAudioVolume>> {
    let enumerator: IMMDeviceEnumerator = CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)?;
    let device = enumerator.GetDefaultAudioEndpoint(eRender, eMultimedia)?;
    let manager: IAudioSessionManager2 = device.Activate(CLSCTX_ALL, None)?;
    let list = manager.GetSessionEnumerator()?;
    let mut out = Vec::new();
    for i in 0..list.GetCount()? {
        let Ok(control) = list.GetSession(i) else { continue };
        let Ok(c2) = control.cast::<IAudioSessionControl2>() else { continue };
        let Ok(pid) = c2.GetProcessId() else { continue };
        if pid == 0 {
            continue;
        }
        let exe = process_name(pid);
        let pfn = if aumid.contains('!') { package_family(pid) } else { None };
        if players::matches_process(aumid, &exe, pfn.as_deref()) {
            if let Ok(v) = control.cast::<ISimpleAudioVolume>() {
                out.push(v);
            }
        }
    }
    Ok(out)
}
