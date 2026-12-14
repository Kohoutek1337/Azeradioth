pub mod audio;
pub mod install;
pub mod media;
pub mod strip;
pub mod util;
pub mod wow;

use crate::link::{self, Link};
use crate::log;
use crate::proto::{self, Request};
use std::path::Path;
use std::time::{Duration, Instant};
use util::{pcwstr, wide};
use windows::Win32::Foundation::{CloseHandle, GetLastError, ERROR_ALREADY_EXISTS, HANDLE, WAIT_OBJECT_0};
use windows::Win32::System::Com::{CoInitializeEx, COINIT_MULTITHREADED};
use windows::Win32::System::Threading::{CreateEventW, CreateMutexW, WaitForSingleObject};
use windows::Win32::UI::HiDpi::{SetProcessDpiAwarenessContext, DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2};

pub fn main() {
    unsafe {
        let _ = SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
        let _ = CoInitializeEx(None, COINIT_MULTITHREADED);
    }
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.iter().any(|a| a == "--uninstall") {
        install::uninstall();
        return;
    }
    let this = std::env::current_exe().unwrap_or_default();
    if !install::same_file(&this, &install::installed_exe()) {
        install::install(&this, args.iter().any(|a| a == "--update"));
        return;
    }
    run();
}

fn quit_requested(quit: HANDLE, wait_ms: u32) -> bool {
    unsafe { WaitForSingleObject(quit, wait_ms) == WAIT_OBJECT_0 }
}

fn run() {
    let (m, q) = (wide(install::MUTEX), wide(install::QUIT));
    let mutex = unsafe { CreateMutexW(None, false, pcwstr(&m)) };
    if unsafe { GetLastError() } == ERROR_ALREADY_EXISTS {
        return;
    }
    let Ok(quit) = (unsafe { CreateEventW(None, true, false, pcwstr(&q)) }) else { return };
    log!("helper {} started", env!("CARGO_PKG_VERSION"));

    while !quit_requested(quit, 2000) {
        let Some(w) = wow::find() else { continue };
        if install::maybe_update(&w.addon) {
            break;
        }
        active(&w, quit);
    }
    log!("helper exits");
    unsafe {
        let _ = CloseHandle(quit);
        if let Ok(m) = mutex {
            let _ = CloseHandle(m);
        }
    }
}

fn write_status(addon: &Path, pools: bool) {
    let s = format!(
        "-- Written by the Azeradioth Helper while WoW is running. Do not edit.\r\n\
         AzeradiothHelperStatus = {{ version = \"{}\", heartbeat = {}, pools = {} }}\r\n",
        env!("CARGO_PKG_VERSION"),
        link::unix_now(),
        pools
    );
    let _ = link::write_atomic(&addon.join("HelperStatus.lua"), s.as_bytes());
}

fn active(w: &wow::Wow, quit: HANDLE) {
    let live = w.addon.join("Live");
    log!("active: {}", w.addon.display());
    if !link::pools_ready(&live) {
        let t = Instant::now();
        match link::create_pools(&live) {
            Ok(()) => log!("created the file pools in {:.1} s", t.elapsed().as_secs_f32()),
            Err(e) => log!("could not create the file pools: {}", e),
        }
    }
    let pools = link::pools_ready(&live);
    write_status(&w.addon, pools);

    let Some(strip) = strip::Strip::new() else {
        log!("screen capture unavailable");
        return;
    };
    let mut link = Link::new(live);
    let mut media = media::Media::new();
    let mut last_msg: Option<(u8, u8)> = None;
    let mut last_poll = Instant::now() - Duration::from_secs(10);
    let mut last_band = Instant::now();
    let mut last_status = Instant::now();
    let mut refresh_at: Option<Instant> = None;
    let mut force = false;

    while !quit_requested(quit, 40) {
        if !wow::alive(w.hwnd) {
            break;
        }
        if wow::foreground(w.hwnd) {
            if let Some(msg) = strip.read(w.hwnd) {
                if last_msg != Some((msg.seq, msg.crc)) {
                    last_msg = Some((msg.seq, msg.crc));
                    match proto::parse_request(&msg.payload) {
                        Some(Request::Hello(c)) => {
                            if link.on_cursors(c) {
                                log!("new addon session {}", c.nonce);
                                force = true;
                            }
                        }
                        Some(Request::Command(c, k, a)) => {
                            if link.on_cursors(c) {
                                force = true;
                            }
                            media.command(k, a);
                            refresh_at = Some(Instant::now() + Duration::from_millis(300));
                        }
                        None => {}
                    }
                }
            }
        }
        let refresh = refresh_at.map(|t| Instant::now() >= t).unwrap_or(false);
        if pools && link.nonce.is_some() && (force || refresh || last_poll.elapsed() >= Duration::from_millis(500)) {
            last_poll = Instant::now();
            if refresh {
                refresh_at = None;
            }
            let state = media.read();
            if force || link.differs(&state) {
                force = false;
                if let Err(e) = link.publish(&state, media.cover.as_deref()) {
                    log!("publish failed: {}", e);
                }
            }
        }
        if link.nonce.is_some() && last_band.elapsed() >= Duration::from_secs(1) {
            last_band = Instant::now();
            let _ = link.extend_band();
        }
        if last_status.elapsed() >= Duration::from_secs(30) {
            last_status = Instant::now();
            write_status(&w.addon, pools);
        }
    }
    log!("WoW closed, sleeping");
}
