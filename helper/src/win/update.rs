//! Self-update from GitHub: at most once a day, only while WoW isn't running. Downloads the
//! newest helper, checks it against the release's SHA256SUMS.txt and hands over to it.
//! Switched off with the tray menu (a file "no_autoupdate" in the data folder).

use super::util::wide;
use crate::log::data_dir;
use crate::updates::{self, ASSET, REPO};
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicU8, Ordering};
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};
use windows::core::{w, PCWSTR};
use windows::Win32::Networking::WinHttp::{
    WinHttpCloseHandle, WinHttpConnect, WinHttpOpen, WinHttpOpenRequest, WinHttpQueryHeaders, WinHttpReadData,
    WinHttpReceiveResponse, WinHttpSendRequest, WinHttpSetTimeouts, INTERNET_DEFAULT_HTTPS_PORT,
    WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY, WINHTTP_FLAG_SECURE, WINHTTP_QUERY_FLAG_NUMBER, WINHTTP_QUERY_STATUS_CODE,
};

const DAY: u64 = 24 * 3600;
const MAX_SIZE: usize = 16 << 20;

/// What a check found, for the tray: 0 nothing yet, 1 up to date, 2 update ready, 3 failed.
pub static RESULT: AtomicU8 = AtomicU8::new(0);
static RUNNING: AtomicBool = AtomicBool::new(false);
static READY: Mutex<Option<(String, PathBuf)>> = Mutex::new(None);

fn flag() -> PathBuf {
    data_dir().join("no_autoupdate")
}

pub fn enabled() -> bool {
    !flag().exists()
}

pub fn toggle() {
    if enabled() {
        let _ = std::fs::write(flag(), b"1");
        log!("automatic updates off");
    } else {
        let _ = std::fs::remove_file(flag());
        log!("automatic updates on");
    }
}

fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

fn last_check() -> u64 {
    std::fs::read_to_string(data_dir().join("last_update_check.txt"))
        .ok()
        .and_then(|s| s.trim().parse().ok())
        .unwrap_or(0)
}

/// Start a check in the background when it's due (or `now` = asked for in the tray).
pub fn check(asked: bool) {
    if !asked && (!enabled() || now().saturating_sub(last_check()) < DAY) {
        return;
    }
    if RUNNING.swap(true, Ordering::SeqCst) {
        return;
    }
    let _ = std::fs::write(data_dir().join("last_update_check.txt"), now().to_string());
    std::thread::spawn(move || {
        let r = run();
        match &r {
            Ok(Some((v, _))) => log!("update {} downloaded and checked", v),
            Ok(None) => log!("update check: {} is the newest", env!("CARGO_PKG_VERSION")),
            Err(e) => log!("update check failed: {}", e),
        }
        RESULT.store(
            match &r {
                Ok(Some(_)) => 2,
                Ok(None) => 1,
                Err(_) => 3,
            },
            Ordering::SeqCst,
        );
        if let Ok(Some(x)) = r {
            *READY.lock().unwrap() = Some(x);
        }
        RUNNING.store(false, Ordering::SeqCst);
    });
}

/// A checked new helper, ready to take over: (version, program).
pub fn take_ready() -> Option<(String, PathBuf)> {
    READY.lock().ok()?.take()
}

fn run() -> Result<Option<(String, PathBuf)>, String> {
    let list = get("api.github.com", &format!("/repos/{}/releases?per_page=10", REPO))?;
    let list = String::from_utf8_lossy(&list).to_string();
    let Some(v) = updates::newest_release(&list) else { return Err("no releases".into()) };
    if updates::version_num(&v) <= updates::version_num(env!("CARGO_PKG_VERSION")) {
        return Ok(None);
    }
    let base = format!("/{}/releases/download/v{}", REPO, v);
    let sums = get("github.com", &format!("{}/SHA256SUMS.txt", base))?;
    let want = updates::checksum_for(&String::from_utf8_lossy(&sums), ASSET).ok_or("no checksum for the helper")?;
    let exe = get("github.com", &format!("{}/{}", base, ASSET))?;
    if updates::sha256(&exe) != want {
        return Err("checksum mismatch, update discarded".into());
    }
    if exe.len() < 64 * 1024 || &exe[..2] != b"MZ" {
        return Err("not a program".into());
    }
    let dir = data_dir().join("update");
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let path = dir.join(ASSET);
    std::fs::write(&path, &exe).map_err(|e| e.to_string())?;
    Ok(Some((v, path)))
}

struct H(*mut core::ffi::c_void);
impl Drop for H {
    fn drop(&mut self) {
        if !self.0.is_null() {
            unsafe {
                let _ = WinHttpCloseHandle(self.0);
            }
        }
    }
}

/// HTTPS GET (follows redirects, as GitHub's downloads need).
fn get(host: &str, path: &str) -> Result<Vec<u8>, String> {
    unsafe {
        let agent = wide(&format!("AzeradiothHelper/{}", env!("CARGO_PKG_VERSION")));
        let session = H(WinHttpOpen(
            PCWSTR(agent.as_ptr()),
            WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY,
            PCWSTR::null(),
            PCWSTR::null(),
            0,
        ));
        if session.0.is_null() {
            return Err("no internet session".into());
        }
        let _ = WinHttpSetTimeouts(session.0, 10_000, 10_000, 20_000, 30_000);
        let h = wide(host);
        let conn = H(WinHttpConnect(session.0, PCWSTR(h.as_ptr()), INTERNET_DEFAULT_HTTPS_PORT, 0));
        if conn.0.is_null() {
            return Err(format!("cannot reach {}", host));
        }
        let p = wide(path);
        let req = H(WinHttpOpenRequest(
            conn.0,
            w!("GET"),
            PCWSTR(p.as_ptr()),
            PCWSTR::null(),
            PCWSTR::null(),
            std::ptr::null(),
            WINHTTP_FLAG_SECURE,
        ));
        if req.0.is_null() {
            return Err("request failed".into());
        }
        let headers: Vec<u16> = "Accept: application/vnd.github+json, */*\r\n".encode_utf16().collect();
        WinHttpSendRequest(req.0, Some(&headers), None, 0, 0, 0).map_err(|e| e.to_string())?;
        WinHttpReceiveResponse(req.0, std::ptr::null_mut()).map_err(|e| e.to_string())?;
        let mut status = 0u32;
        let mut len = 4u32;
        let mut idx = 0u32;
        WinHttpQueryHeaders(
            req.0,
            WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER,
            PCWSTR::null(),
            Some(&mut status as *mut u32 as *mut _),
            &mut len,
            &mut idx,
        )
        .map_err(|e| e.to_string())?;
        if status != 200 {
            return Err(format!("{} answered {}", host, status));
        }
        let mut out = Vec::new();
        let mut buf = vec![0u8; 64 * 1024];
        loop {
            let mut n = 0u32;
            WinHttpReadData(req.0, buf.as_mut_ptr() as *mut _, buf.len() as u32, &mut n).map_err(|e| e.to_string())?;
            if n == 0 {
                break;
            }
            out.extend_from_slice(&buf[..n as usize]);
            if out.len() > MAX_SIZE {
                return Err("download too large".into());
            }
        }
        Ok(out)
    }
}
