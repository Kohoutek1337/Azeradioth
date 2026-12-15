//! Install to %LOCALAPPDATA%\Azeradioth, start with Windows, update, uninstall,
//! and retire the older CozyTunes helper.

use super::util::{pcwstr, wide};
use crate::log::data_dir;
use std::os::windows::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::Duration;
use windows::core::{w, PCWSTR};
use windows::Win32::Foundation::{CloseHandle, HWND};
use windows::Win32::Foundation::ERROR_SUCCESS;
use windows::Win32::System::Registry::{
    RegCloseKey, RegCreateKeyExW, RegDeleteKeyValueW, RegGetValueW, RegSetValueExW, HKEY, HKEY_CURRENT_USER,
    KEY_SET_VALUE, REG_OPTION_NON_VOLATILE, REG_SZ, RRF_RT_REG_SZ,
};
use windows::Win32::System::Threading::{OpenEventW, OpenMutexW, SetEvent, EVENT_MODIFY_STATE, SYNCHRONIZATION_SYNCHRONIZE};
use windows::Win32::UI::WindowsAndMessaging::{MessageBoxW, MB_ICONERROR, MB_ICONINFORMATION, MB_OK};

pub const MUTEX: &str = "Local\\AzeradiothHelper_Instance";
pub const QUIT: &str = "Local\\AzeradiothHelper_Quit";
const RUN_KEY: PCWSTR = w!("Software\\Microsoft\\Windows\\CurrentVersion\\Run");
const DETACHED_PROCESS: u32 = 0x0000_0008;
const CREATE_NO_WINDOW: u32 = 0x0800_0000;
const RUN_VALUE: PCWSTR = w!("AzeradiothHelper");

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
            let _ = RegSetValueExW(key, RUN_VALUE, 0, REG_SZ, Some(bytes));
            let _ = RegCloseKey(key);
        }
    }
}

fn remove_autostart(name: PCWSTR) {
    unsafe {
        let _ = RegDeleteKeyValueW(HKEY_CURRENT_USER, RUN_KEY, name);
    }
}

/// Set by "Start with Windows" in the tray menu being switched off; updates respect it.
fn no_autostart_flag() -> PathBuf {
    data_dir().join("no_autostart")
}

pub fn autostart_enabled() -> bool {
    let mut size = 0u32;
    unsafe { RegGetValueW(HKEY_CURRENT_USER, RUN_KEY, RUN_VALUE, RRF_RT_REG_SZ, None, None, Some(&mut size)) == ERROR_SUCCESS }
}

pub fn toggle_autostart() {
    if autostart_enabled() {
        remove_autostart(RUN_VALUE);
        let _ = std::fs::write(no_autostart_flag(), b"1");
        log!("autostart off");
    } else {
        set_autostart(&installed_exe());
        let _ = std::fs::remove_file(no_autostart_flag());
        log!("autostart on");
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
    if !no_autostart_flag().exists() {
        set_autostart(&target);
    }
    launch(&target, &[]);
    if !silent {
        message(
            &format!(
                "{} {}\n\n{}\n\n{}",
                super::tray::tr("Azeradioth Helper is installed and running:", "Der Azeradioth Helper ist installiert und läuft:"),
                env!("CARGO_PKG_VERSION"),
                super::tray::tr(
                    "You find it in the tray (the icon near the clock). It starts with Windows and only works \
                     while WoW is running.\n\nPlay some music and type /reload in WoW.",
                    "Du findest ihn im Infobereich (das Symbol neben der Uhr). Er startet mit Windows und arbeitet \
                     nur, während WoW läuft.\n\nSpiel Musik ab und tippe /reload in WoW.",
                ),
                super::tray::tr(
                    "It starts with Windows (an entry under Run in your user's registry) and checks GitHub for its \
                     own updates once a day; no personal data is sent. Both can be switched off in its tray menu.",
                    "Er startet mit Windows (ein Eintrag unter Run in deiner Registry) und prüft einmal am Tag bei \
                     GitHub auf Updates für sich selbst; dabei werden keine persönlichen Daten gesendet. Beides lässt \
                     sich im Tray-Menü abschalten.",
                ),
            ),
            false,
        );
    }
}

/// The addon folder the helper last worked with.
pub fn known_addon() -> Option<PathBuf> {
    let p = PathBuf::from(std::fs::read_to_string(data_dir().join("addon_path.txt")).ok()?.trim());
    p.join("Azeradioth.toc").exists().then_some(p)
}

/// Remove everything the helper put on this computer. `running_self`: called by the
/// helper that is being removed (its own program file goes after it has exited).
pub fn remove_all(running_self: bool) {
    remove_autostart(RUN_VALUE);
    if let Some(addon) = known_addon() {
        let _ = std::fs::remove_dir_all(addon.join("Live"));
        let _ = std::fs::write(
            addon.join("HelperStatus.lua"),
            b"-- Written by the Azeradioth Helper while WoW is running. Do not edit.\r\nAzeradiothHelperStatus = nil\r\n",
        );
    }
    let dir = data_dir();
    log!("uninstalling");
    if running_self {
        // cmd waits a moment, then removes the folder (with this program) once it has exited
        let script = format!("ping -n 3 127.0.0.1 >nul & rmdir /s /q \"{}\"", dir.display());
        let _ = Command::new("cmd").args(["/c", &script]).creation_flags(CREATE_NO_WINDOW).spawn();
    } else {
        let _ = std::fs::remove_dir_all(&dir);
    }
}

pub fn uninstall() {
    stop(QUIT, MUTEX);
    let this = std::env::current_exe().unwrap_or_default();
    remove_all(same_file(&this, &installed_exe()));
    message(
        super::tray::tr(
            "The Azeradioth Helper was stopped and removed.",
            "Der Azeradioth Helper wurde beendet und entfernt.",
        ),
        false,
    );
}

/// Wait until the helper that asked for a restart has gone.
pub fn wait_for_exit() {
    let m = wide(MUTEX);
    for _ in 0..100 {
        match unsafe { OpenMutexW(SYNCHRONIZATION_SYNCHRONIZE, false, pcwstr(&m)) } {
            Ok(h) => {
                unsafe {
                    let _ = CloseHandle(h);
                }
                std::thread::sleep(Duration::from_millis(100));
            }
            Err(_) => break,
        }
    }
}

/// A newer helper next to the addon? Hand over to it.
pub fn maybe_update(addon: &Path) -> bool {
    let helper = addon.join("Helper");
    let exe = helper.join("AzeradiothHelper.exe");
    let Ok(v) = std::fs::read_to_string(helper.join("version.txt")) else { return false };
    if exe.exists() && crate::updates::version_num(v.trim()) > crate::updates::version_num(env!("CARGO_PKG_VERSION")) {
        log!("newer helper {} in the addon folder, handing over", v.trim());
        return launch(&exe, &["--update"]);
    }
    false
}

