//! Finding the WoW Forever window and the Azeradioth addon folder.

use super::util::{from_wide, process_path, window_pid};
use crate::log;
use crate::log::data_dir;
use std::path::PathBuf;
use std::time::{Duration, Instant};
use windows::Win32::Foundation::{BOOL, HWND, LPARAM, TRUE};
use windows::Win32::UI::WindowsAndMessaging::{EnumWindows, GetClassNameW, GetForegroundWindow, GetWindowTextW, IsWindow, IsWindowVisible};

const CLASSES: [&str; 3] = ["waApplication Window", "GxWindowClass", "GxWindowClassD3d"];

unsafe extern "system" fn collect(hwnd: HWND, lparam: LPARAM) -> BOOL {
    let list = &mut *(lparam.0 as *mut Vec<HWND>);
    list.push(hwnd);
    TRUE
}

fn class_and_title(hwnd: HWND) -> (String, String) {
    let mut c = [0u16; 128];
    let mut t = [0u16; 256];
    unsafe {
        GetClassNameW(hwnd, &mut c);
        GetWindowTextW(hwnd, &mut t);
    }
    (from_wide(&c), from_wide(&t))
}

fn saved_addon_dir() -> Option<PathBuf> {
    let p = PathBuf::from(std::fs::read_to_string(data_dir().join("addon_path.txt")).ok()?.trim());
    p.join("Azeradioth.toc").exists().then_some(p)
}

pub struct Wow {
    pub hwnd: HWND,
    pub addon: PathBuf,
}

static mut LAST_LOG: Option<Instant> = None;

pub fn find() -> Option<Wow> {
    let mut all: Vec<HWND> = Vec::new();
    unsafe {
        let _ = EnumWindows(Some(collect), LPARAM(&mut all as *mut _ as isize));
    }
    let verbose = unsafe {
        #[allow(static_mut_refs)]
        let due = LAST_LOG.map(|t| t.elapsed() > Duration::from_secs(60)).unwrap_or(true);
        if due { LAST_LOG = Some(Instant::now()); }
        due
    };
    let mut fallback = None;
    for hwnd in all {
        let (class, title) = class_and_title(hwnd);
        let is_wow = CLASSES.contains(&class.as_str())
            || (title.starts_with("World of Warcraft") && unsafe { IsWindowVisible(hwnd).as_bool() });
        if !is_wow {
            continue;
        }
        let exe = process_path(window_pid(hwnd));
        let addon = exe.as_ref().and_then(|e| e.parent()).map(|d| d.join("Interface").join("AddOns").join("Azeradioth"));
        if verbose {
            log!("WoW window: class={} title={} exe={:?}", class, title, exe);
        }
        if let Some(a) = addon.filter(|a| a.join("Azeradioth.toc").exists()) {
            return Some(Wow { hwnd, addon: a });
        }
        if fallback.is_none() {
            fallback = saved_addon_dir().map(|addon| Wow { hwnd, addon });
        }
    }
    fallback
}

pub fn alive(hwnd: HWND) -> bool {
    unsafe { IsWindow(hwnd).as_bool() }
}

pub fn foreground(hwnd: HWND) -> bool {
    unsafe { GetForegroundWindow() == hwnd }
}
