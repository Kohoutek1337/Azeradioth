//! Install to %LOCALAPPDATA%\Azeradioth, start with Windows, update, uninstall,
//! and retire the older CozyTunes helper.

use super::util::{pcwstr, wide};
use crate::log;
use crate::log::data_dir;
use std::os::windows::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::Duration;
use windows::core::{w, PCWSTR};
use windows::Win32::Foundation::{CloseHandle, HWND};
use windows::Win32::System::Registry::{
    RegCloseKey, RegCreateKeyExW, RegDeleteKeyValueW, RegSetValueExW, HKEY, HKEY_CURRENT_USER, KEY_SET_VALUE,
    REG_OPTION_NON_VOLATILE, REG_SZ,
};
use windows::Win32::System::Threading::{OpenEventW, OpenMutexW, SetEvent, EVENT_MODIFY_STATE, SYNCHRONIZATION_SYNCHRONIZE};
use windows::Win32::UI::WindowsAndMessaging::{MessageBoxW, MB_ICONERROR, MB_ICONINFORMATION, MB_OK};

pub const MUTEX: &str = "Local\\AzeradiothHelper_Instance";
pub const QUIT: &str = "Local\\AzeradiothHelper_Quit";
const RUN_KEY: PCWSTR = w!("Software\\Microsoft\\Windows\\CurrentVersion\\Run");
const DETACHED_PROCESS: u32 = 0x0000_0008;

pub fn installed_exe() -> PathBuf {
    data_dir().join("AzeradiothHelper.exe")
}

pub fn same_file(a: &Path, b: &Path) -> bool {
    let norm = |p: &Path| p.to_string_lossy().to_lowercase().replace('/', "\\");
    norm(a) == norm(b)
}

fn message(text: &str, error: bool) {
    let t = wide(text);
    unsafe {
        MessageBoxW(HWND::default(), pcwstr(&t), w!("Azeradioth"), MB_OK | if error { MB_ICONERROR } else { MB_ICONINFORMATION });
    }
}

/// Ask a running helper (by its quit event name) to stop, and wait until it's gone.
fn stop(quit: &str, mutex: &str) {
    unsafe {
        let q = wide(quit);
        if let Ok(h) = OpenEventW(EVENT_MODIFY_STATE, false, pcwstr(&q)) {
            let _ = SetEvent(h);
            let _ = CloseHandle(h);
        }
        let m = wide(mutex);
        for _ in 0..60 {
            match OpenMutexW(SYNCHRONIZATION_SYNCHRONIZE, false, pcwstr(&m)) {
                Ok(h) => {
                    let _ = CloseHandle(h);
                    std::thread::sleep(Duration::from_millis(100));
                }
                Err(_) => break,
            }
        }
    }
}

fn set_autostart(exe: &Path) {
    unsafe {
        let mut key = HKEY::default();
        if RegCreateKeyExW(HKEY_CURRENT_USER, RUN_KEY, 0, PCWSTR::null(), REG_OPTION_NON_VOLATILE, KEY_SET_VALUE, None, &mut key, None).is_ok() {
            let value = wide(&format!("\"{}\"", exe.display()));
            let bytes = std::slice::from_raw_parts(value.as_ptr() as *const u8, value.len() * 2);
            let _ = RegSetValueExW(key, w!("AzeradiothHelper"), 0, REG_SZ, Some(bytes));
            let _ = RegCloseKey(key);
        }
    }
}

fn remove_autostart(name: PCWSTR) {
    unsafe {
        let _ = RegDeleteKeyValueW(HKEY_CURRENT_USER, RUN_KEY, name);
    }
}

/// The CozyTunes helper (0.1 - 0.3) is replaced by this one.
fn retire_cozytunes() {
    stop("Local\\CozyTunesHelper_Quit", "Local\\CozyTunesHelper_Instance");
    remove_autostart(w!("CozyTunesHelper"));
    if let Some(base) = std::env::var_os("LOCALAPPDATA") {
        let old = PathBuf::from(base).join("CozyTunes");
        if old.join("CozyTunesHelper.exe").exists() {
            let _ = std::fs::remove_file(old.join("CozyTunesHelper.exe"));
            log!("retired the CozyTunes helper");
        }
    }
}

pub fn launch(exe: &Path, args: &[&str]) -> bool {
    Command::new(exe).args(args).creation_flags(DETACHED_PROCESS).spawn().is_ok()
}

pub fn install(this: &Path, silent: bool) {
    let target = installed_exe();
    log!("install {} from {} (silent={})", env!("CARGO_PKG_VERSION"), this.display(), silent);
    retire_cozytunes();
    stop(QUIT, MUTEX);
    let _ = std::fs::create_dir_all(data_dir());

    // remember the addon folder: <addon>\Helper\AzeradiothHelper.exe
    if let Some(addon) = this.parent().and_then(|p| p.parent()) {
        if addon.join("Azeradioth.toc").exists() {
            let _ = std::fs::write(data_dir().join("addon_path.txt"), addon.to_string_lossy().as_bytes());
        }
    }

    let mut copied = false;
    for _ in 0..25 {
        if std::fs::copy(this, &target).is_ok() {
            copied = true;
            break;
        }
        std::thread::sleep(Duration::from_millis(200));
    }
    if !copied {
        log!("copy to {} failed", target.display());
        if !silent {
            message("The Azeradioth Helper could not be installed (copy failed).", true);
        }
        return;
    }
    set_autostart(&target);
    launch(&target, &[]);
    if !silent {
        message(
            &format!(
                "Azeradioth Helper {} is installed and running.\n\n\
                 It starts with Windows by itself and only wakes up while WoW is running.\n\
                 Play something in Spotify and type /reload in WoW.\n\n\
                 To remove it: run AzeradiothHelper.exe --uninstall",
                env!("CARGO_PKG_VERSION")
            ),
            false,
        );
    }
}

pub fn uninstall() {
    stop(QUIT, MUTEX);
    remove_autostart(w!("AzeradiothHelper"));
    let _ = std::fs::remove_file(installed_exe());
    message("The Azeradioth Helper was stopped and removed from autostart.", false);
}

/// A newer helper next to the addon? Hand over to it.
pub fn maybe_update(addon: &Path) -> bool {
    let helper = addon.join("Helper");
    let exe = helper.join("AzeradiothHelper.exe");
    let Ok(v) = std::fs::read_to_string(helper.join("version.txt")) else { return false };
    if exe.exists() && version_num(v.trim()) > version_num(env!("CARGO_PKG_VERSION")) {
        log!("newer helper {} in the addon folder, handing over", v.trim());
        return launch(&exe, &["--update"]);
    }
    false
}

fn version_num(v: &str) -> u32 {
    let mut n = 0;
    for p in v.split('.').take(3) {
        n = n * 1000 + p.parse::<u32>().unwrap_or(0);
    }
    n
}
