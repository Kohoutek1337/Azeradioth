pub mod audio;
pub mod install;
pub mod media;
pub mod strip;
pub mod tray;
pub mod update;
pub mod util;
pub mod wow;

use crate::link::{self, Link, MediaState};
use crate::proto::{self, Request};
use std::path::Path;
use std::time::{Duration, Instant};
use tray::tr;
use util::{pcwstr, wide};
use windows::Win32::Foundation::{CloseHandle, GetLastError, ERROR_ALREADY_EXISTS, HANDLE};
use windows::Win32::System::Com::{CoInitializeEx, COINIT_MULTITHREADED};
use windows::Win32::System::Threading::{CreateEventW, CreateMutexW};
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
    if args.iter().any(|a| a == "--restart") {
        install::wait_for_exit();
    }
    run();
}

fn run() {
    let (m, q) = (wide(install::MUTEX), wide(install::QUIT));
    let mutex = unsafe { CreateMutexW(None, false, pcwstr(&m)) };
    if unsafe { GetLastError() } == ERROR_ALREADY_EXISTS {
        return;
    }
    let Ok(quit) = (unsafe { CreateEventW(None, true, false, pcwstr(&q)) }) else { return };
    log!("helper {} started", env!("CARGO_PKG_VERSION"));
    media::load_pref();
    tray::create();
    let mut media = media::Media::new();

    let mut updating = false;
    while !tray::wait(quit, 1000) {
        let Some(w) = wow::find() else {
            idle_status(tr("WoW: not running", "WoW: nicht gestartet"));
            // updates only while nobody plays
            update::check(false);
            if let Some((v, exe)) = update::take_ready() {
                log!("handing over to {}", v);
                if install::launch(&exe, &["--update"]) {
                    updating = true;
                    break;
                }
            }
            continue;
        };
        if install::maybe_update(&w.addon) {
            updating = true;
            break;
        }
        active(&w, quit, &mut media);
        media.unduck_now();
    }
    media.unduck_now();
    tray::remove();
    let reason = tray::stop_reason();
    unsafe {
        let _ = CloseHandle(quit);
        if let Ok(m) = mutex {
            let _ = CloseHandle(m);
        }
    }
    match reason {
        tray::STOP_UNINSTALL => {
            install::remove_all(true);
            return; // no more logging: the folder is on its way out
        }
        tray::STOP_RESTART => {
            log!("restarting");
            install::launch(&install::installed_exe(), &["--restart"]);
        }
        _ => {}
    }
    log!("helper exits{}", if updating { " for an update" } else { "" });
}

fn idle_status(line: &str) {
    let tip = format!("Azeradioth Helper {}\n{}", env!("CARGO_PKG_VERSION"), line);
    tray::status(&tip, false, &[]);
}

fn short(s: &str, n: usize) -> String {
    if s.chars().count() <= n {
        s.to_string()
    } else {
        s.chars().take(n - 1).collect::<String>() + "\u{2026}"
    }
}

/// The tooltip: version, WoW, and what plays. At most 127 characters.
fn show_status(connected: bool, st: Option<&MediaState>, available: &[usize]) {
    let wow = if connected {
        tr("WoW: connected", "WoW: verbunden")
    } else {
        tr("WoW: running, waiting for the addon", "WoW: läuft, warte auf das Addon")
    };
    let music = match st {
        Some(s) if s.app_found && !s.title.is_empty() => {
            format!("{} {}: {}", if s.playing { "\u{25B6}" } else { "\u{275A}\u{275A}" }, s.app, short(&s.title, 40))
        }
        Some(s) if s.app_found => s.app.clone(),
        Some(_) => tr("No music app found", "Keine Musik-App gefunden").to_string(),
        None => String::new(),
    };
    let mut tip = format!("Azeradioth Helper {}\n{}", env!("CARGO_PKG_VERSION"), wow);
    if !music.is_empty() {
        tip.push('\n');
        tip.push_str(&music);
    }
    tray::status(&short(&tip, 127), connected, available);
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

fn active(w: &wow::Wow, quit: HANDLE, media: &mut media::Media) {
    let live = w.addon.join("Live");
    log!("active: {}", w.addon.display());
    let _ = std::fs::write(crate::log::data_dir().join("addon_path.txt"), w.addon.to_string_lossy().as_bytes());
    if !link::pools_ready(&live) {
        idle_status(tr("Preparing files for WoW\u{2026}", "Bereite Dateien für WoW vor\u{2026}"));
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
    let mut last_msg: Option<(u8, u8)> = None;
    let mut last_poll = Instant::now() - Duration::from_secs(10);
    let mut last_band = Instant::now();
    let mut last_status = Instant::now();
    let mut last_heard: Option<Instant> = None;
    let mut refresh_at: Option<Instant> = None;
    let mut force = false;
    let mut state: Option<MediaState> = None;
    show_status(false, None, &[]);

    while !tray::wait(quit, 40) {
        if !wow::alive(w.hwnd) {
            break;
        }
        media.tick();
        if wow::foreground(w.hwnd) {
            if let Some(msg) = strip.read(w.hwnd) {
                last_heard = Some(Instant::now());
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
            let s = media.read();
            if force || link.differs(&s) {
                force = false;
                if let Err(e) = link.publish(&s, media.cover.as_deref()) {
                    log!("publish failed: {}", e);
                }
            }
            state = Some(s);
        }
        if link.nonce.is_some() && last_band.elapsed() >= Duration::from_secs(1) {
            last_band = Instant::now();
            let _ = link.extend_band();
            // heartbeats come every 20 s while WoW is in front
            let connected = last_heard.map(|t| t.elapsed() < Duration::from_secs(90)).unwrap_or(false);
            show_status(connected, state.as_ref(), &media.available);
        }
        if last_status.elapsed() >= Duration::from_secs(30) {
            last_status = Instant::now();
            write_status(&w.addon, pools);
        }
    }
    log!("WoW closed, sleeping");
}
