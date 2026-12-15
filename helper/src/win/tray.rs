//! The tray icon: shows that the helper runs and what it sees, with a menu to choose the music
//! app, start with Windows, open the log, restart, quit or uninstall.

use super::install;
use super::update;
use super::media;
use super::util::{pcwstr, wide};
use crate::log::data_dir;
use crate::players;
use std::cell::RefCell;
use std::sync::atomic::{AtomicBool, AtomicU8, Ordering};
use std::time::{Duration, Instant};
use windows::core::{w, PCWSTR};
use windows::Win32::Foundation::{HANDLE, HINSTANCE, HWND, LPARAM, LRESULT, POINT, WAIT_OBJECT_0, WPARAM};
use windows::Win32::Globalization::GetUserDefaultUILanguage;
use windows::Win32::System::Com::{CoInitializeEx, COINIT_APARTMENTTHREADED};
use windows::Win32::System::LibraryLoader::GetModuleHandleW;
use windows::Win32::UI::Shell::{
    ShellExecuteW, Shell_NotifyIconW, NIF_ICON, NIF_INFO, NIF_MESSAGE, NIF_TIP, NIIF_USER, NIM_ADD, NIM_DELETE,
    NIM_MODIFY, NOTIFYICONDATAW,
};
use windows::Win32::UI::WindowsAndMessaging::{
    AppendMenuW, CreatePopupMenu, CreateWindowExW, DefWindowProcW, DestroyMenu, DispatchMessageW, GetCursorPos,
    GetSystemMetrics, LoadImageW, MessageBoxW, MsgWaitForMultipleObjects, PeekMessageW, PostMessageW,
    RegisterClassW, RegisterWindowMessageW, SetForegroundWindow, TrackPopupMenu, TranslateMessage, HICON, HMENU,
    IDYES, IMAGE_ICON, LR_DEFAULTCOLOR, MB_ICONQUESTION, MB_YESNO, MF_CHECKED, MF_DISABLED, MF_GRAYED, MF_POPUP,
    MF_SEPARATOR, MF_STRING, MSG, PM_REMOVE, QS_ALLINPUT, SM_CXSMICON, SM_CYSMICON, SW_SHOWNORMAL, TPM_BOTTOMALIGN,
    TPM_RETURNCMD, TPM_RIGHTBUTTON, WINDOW_EX_STYLE, WINDOW_STYLE, WM_COMMAND, WM_CONTEXTMENU, WM_LBUTTONUP, WM_NULL,
    WM_RBUTTONUP, WNDCLASSW,
};

pub const GITHUB: &str = "https://github.com/Kohoutek1337/Azeradioth";
const WM_TRAY: u32 = 0x8000 + 1; // WM_APP + 1

const ID_GITHUB: usize = 1;
const ID_AUTOSTART: usize = 2;
const ID_LOG: usize = 3;
const ID_RESTART: usize = 4;
const ID_QUIT: usize = 5;
const ID_UNINSTALL: usize = 6;
const ID_AUTOUPDATE: usize = 7;
const ID_CHECK: usize = 8;
const ID_PLAYER: usize = 100; // + players::KINDS index

/// What the user asked for in the menu; the main loop acts on it.
pub const STOP_NONE: u8 = 0;
pub const STOP_QUIT: u8 = 1;
pub const STOP_RESTART: u8 = 2;
pub const STOP_UNINSTALL: u8 = 3;
static STOP: AtomicU8 = AtomicU8::new(STOP_NONE);
static CONNECTED: AtomicBool = AtomicBool::new(false);
static ASKED_UPDATE: AtomicBool = AtomicBool::new(false);

pub fn stop_reason() -> u8 {
    STOP.load(Ordering::Relaxed)
}

struct Tray {
    hwnd: HWND,
    icon_on: HICON,
    icon_off: HICON,
    tip: String,
    showing_on: bool,
    taskbar_created: u32,
    available: Vec<usize>,
}

thread_local! {
    static TRAY: RefCell<Option<Tray>> = const { RefCell::new(None) };
}

/// In the language Windows speaks: German and English are given here, the other languages WoW
/// has come from i18n.rs (English when a text isn't there).
pub fn tr(en: &'static str, de: &'static str) -> &'static str {
    let lang = unsafe { GetUserDefaultUILanguage() };
    if lang & 0x3ff == 0x07 {
        return de;
    }
    crate::i18n::column(lang).and_then(|c| crate::i18n::lookup(c, en)).unwrap_or(en)
}

fn copy_wide(dst: &mut [u16], s: &str) {
    let mut n = 0;
    for c in s.encode_utf16() {
        if n + 1 >= dst.len() {
            break;
        }
        dst[n] = c;
        n += 1;
    }
    dst[n] = 0;
}

fn load_icon(id: u16) -> HICON {
    unsafe {
        let inst = GetModuleHandleW(None).map(|m| HINSTANCE(m.0)).unwrap_or_default();
        let (cx, cy) = (GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON));
        LoadImageW(inst, PCWSTR(id as usize as *const u16), IMAGE_ICON, cx, cy, LR_DEFAULTCOLOR)
            .map(|h| HICON(h.0))
            .unwrap_or_default()
    }
}

fn base_data(t: &Tray) -> NOTIFYICONDATAW {
    NOTIFYICONDATAW {
        cbSize: std::mem::size_of::<NOTIFYICONDATAW>() as u32,
        hWnd: t.hwnd,
        uID: 1,
        ..Default::default()
    }
}

fn add_icon(t: &Tray) {
    let mut d = base_data(t);
    d.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
    d.uCallbackMessage = WM_TRAY;
    d.hIcon = if t.showing_on { t.icon_on } else { t.icon_off };
    copy_wide(&mut d.szTip, &t.tip);
    unsafe {
        let _ = Shell_NotifyIconW(NIM_ADD, &d);
    }
}

/// Create the tray icon. Call once, on the thread that runs `wait`.
pub fn create() {
    unsafe {
        let inst = GetModuleHandleW(None).map(|m| HINSTANCE(m.0)).unwrap_or_default();
        let class = w!("AzeradiothHelperTray");
        let wc = WNDCLASSW { lpfnWndProc: Some(wndproc), hInstance: inst, lpszClassName: class, ..Default::default() };
        RegisterClassW(&wc);
        let Ok(hwnd) = CreateWindowExW(
            WINDOW_EX_STYLE(0), class, w!("Azeradioth Helper"), WINDOW_STYLE(0), 0, 0, 0, 0, None, None, inst, None,
        ) else {
            log!("tray: no window");
            return;
        };
        let t = Tray {
            hwnd,
            icon_on: load_icon(1),
            icon_off: load_icon(2),
            tip: format!("Azeradioth Helper {}", env!("CARGO_PKG_VERSION")),
            showing_on: false,
            taskbar_created: RegisterWindowMessageW(w!("TaskbarCreated")),
            available: Vec::new(),
        };
        add_icon(&t);
        TRAY.with(|c| *c.borrow_mut() = Some(t));
    }
    welcome();
}

pub fn remove() {
    TRAY.with(|c| {
        if let Some(t) = c.borrow_mut().take() {
            let d = base_data(&t);
            unsafe {
                let _ = Shell_NotifyIconW(NIM_DELETE, &d);
            }
        }
    });
}

/// Update the tooltip (up to 127 characters) and the icon (bright while WoW is connected).
pub fn status(tip: &str, connected: bool, available: &[usize]) {
    CONNECTED.store(connected, Ordering::Relaxed);
    // the answer to "Check for updates now"
    if ASKED_UPDATE.load(Ordering::SeqCst) {
        let r = update::RESULT.load(Ordering::SeqCst);
        if r != 0 {
            ASKED_UPDATE.store(false, Ordering::SeqCst);
            let text = match r {
                1 => tr("You have the newest version.", "Du hast die neueste Version."),
                2 => tr(
                    "A new version is downloaded. It installs itself as soon as WoW is closed.",
                    "Eine neue Version ist geladen. Sie installiert sich, sobald WoW geschlossen ist.",
                ),
                _ => tr(
                    "Couldn't check for updates (no connection to GitHub?). See the log.",
                    "Konnte nicht nach Updates suchen (keine Verbindung zu GitHub?). Details im Log.",
                ),
            };
            balloon(&format!("Azeradioth Helper {}", env!("CARGO_PKG_VERSION")), text);
        }
    }
    TRAY.with(|c| {
        let mut b = c.borrow_mut();
        let Some(t) = b.as_mut() else { return };
        t.available = available.to_vec();
        if t.tip == tip && t.showing_on == connected {
            return;
        }
        t.tip = tip.to_string();
        t.showing_on = connected;
        let mut d = base_data(t);
        d.uFlags = NIF_ICON | NIF_TIP;
        d.hIcon = if connected { t.icon_on } else { t.icon_off };
        copy_wide(&mut d.szTip, tip);
        unsafe {
            let _ = Shell_NotifyIconW(NIM_MODIFY, &d);
        }
    });
}

fn balloon(title: &str, text: &str) {
    TRAY.with(|c| {
        let b = c.borrow();
        let Some(t) = b.as_ref() else { return };
        let mut d = base_data(t);
        d.uFlags = NIF_INFO | NIF_ICON;
        d.hIcon = if t.showing_on { t.icon_on } else { t.icon_off };
        d.dwInfoFlags = NIIF_USER;
        copy_wide(&mut d.szInfoTitle, title);
        copy_wide(&mut d.szInfo, text);
        unsafe {
            let _ = Shell_NotifyIconW(NIM_MODIFY, &d);
        }
    });
}

/// Once per version: say where the helper lives now.
fn welcome() {
    let seen = data_dir().join("seen_version.txt");
    let v = env!("CARGO_PKG_VERSION");
    let before = std::fs::read_to_string(&seen).unwrap_or_default();
    if before.trim() == v {
        return;
    }
    let _ = std::fs::write(&seen, v);
    if !before.trim().is_empty() {
        balloon(
            &format!("Azeradioth Helper {}", v),
            tr("Updated. Have fun!", "Aktualisiert. Viel Spaß!"),
        );
        return;
    }
    balloon(
        &format!("Azeradioth Helper {}", v),
        tr(
            "Runs here in the tray while you play. Right-click the icon to choose your music app, open the log or quit.",
            "Läuft hier im Infobereich, während du spielst. Rechtsklick auf das Symbol: Musik-App wählen, Log öffnen oder beenden.",
        ),
    );
}

/// Wait up to `ms` while handling the tray's messages. True when the helper should stop
/// (the quit event, or Quit/Restart/Uninstall from the menu).
pub fn wait(quit: HANDLE, ms: u32) -> bool {
    let until = Instant::now() + Duration::from_millis(ms as u64);
    loop {
        unsafe {
            let mut msg = MSG::default();
            while PeekMessageW(&mut msg, None, 0, 0, PM_REMOVE).as_bool() {
                let _ = TranslateMessage(&msg);
                DispatchMessageW(&msg);
            }
        }
        if STOP.load(Ordering::Relaxed) != STOP_NONE {
            return true;
        }
        let left = until.saturating_duration_since(Instant::now());
        if left.is_zero() {
            return false;
        }
        let r = unsafe { MsgWaitForMultipleObjects(Some(&[quit]), false, left.as_millis() as u32, QS_ALLINPUT) };
        if r == WAIT_OBJECT_0 {
            return true;
        }
    }
}

/// Open a web page or file with its usual program. ShellExecute wants a single-threaded
/// COM apartment, so it gets a thread of its own.
fn open(target: &str) {
    let t = wide(target);
    std::thread::spawn(move || unsafe {
        let _ = CoInitializeEx(None, COINIT_APARTMENTTHREADED);
        ShellExecuteW(None, w!("open"), pcwstr(&t), None, None, SW_SHOWNORMAL);
    });
}

fn add(menu: HMENU, flags: windows::Win32::UI::WindowsAndMessaging::MENU_ITEM_FLAGS, id: usize, text: &str) {
    let t = wide(text);
    unsafe {
        let _ = AppendMenuW(menu, flags, id, pcwstr(&t));
    }
}

fn show_menu(hwnd: HWND) {
    let (tip, available) =
        TRAY.with(|c| c.borrow().as_ref().map(|t| (t.tip.clone(), t.available.clone())).unwrap_or_default());
    unsafe {
        let Ok(menu) = CreatePopupMenu() else { return };
        // status lines first, greyed
        for line in tip.lines() {
            add(menu, MF_STRING | MF_DISABLED | MF_GRAYED, 0, line);
        }
        add(menu, MF_SEPARATOR, 0, "");
        if let Ok(sub) = CreatePopupMenu() {
            let pref = media::PREF.load(Ordering::Relaxed) as usize;
            for (i, name) in players::KINDS.iter().enumerate() {
                let label = if i == players::AUTO {
                    tr("Automatic", "Automatisch").to_string()
                } else if available.contains(&i) {
                    format!("{}  \u{2022}", name)
                } else {
                    name.to_string()
                };
                add(sub, MF_STRING | if i == pref { MF_CHECKED } else { MF_STRING }, ID_PLAYER + i, &label);
            }
            add(menu, MF_STRING | MF_POPUP, sub.0 as usize, tr("Music app", "Musik-App"));
        }
        add(menu, MF_STRING, ID_GITHUB, tr("Azeradioth on GitHub", "Azeradioth auf GitHub"));
        let auto = if install::autostart_enabled() { MF_CHECKED } else { MF_STRING };
        add(menu, MF_STRING | auto, ID_AUTOSTART, tr("Start with Windows", "Mit Windows starten"));
        add(menu, MF_STRING, ID_LOG, tr("Open log", "Log öffnen"));
        // rarely needed and not to be hit by accident: in a submenu
        if let Ok(more) = CreatePopupMenu() {
            let au = if update::enabled() { MF_CHECKED } else { MF_STRING };
            add(more, MF_STRING | au, ID_AUTOUPDATE, tr("Update automatically", "Automatisch aktualisieren"));
            add(more, MF_STRING, ID_CHECK, tr("Check for updates now", "Jetzt nach Updates suchen"));
            add(more, MF_SEPARATOR, 0, "");
            add(more, MF_STRING, ID_RESTART, tr("Restart helper", "Helper neu starten"));
            add(more, MF_SEPARATOR, 0, "");
            add(more, MF_STRING, ID_UNINSTALL, tr("Uninstall helper\u{2026}", "Helper deinstallieren\u{2026}"));
            add(menu, MF_STRING | MF_POPUP, more.0 as usize, tr("More", "Weitere"));
        }
        add(menu, MF_SEPARATOR, 0, "");
        add(menu, MF_STRING, ID_QUIT, tr("Quit", "Beenden"));

        let mut pt = POINT::default();
        let _ = GetCursorPos(&mut pt);
        let _ = SetForegroundWindow(hwnd);
        let id = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_BOTTOMALIGN, pt.x, pt.y, 0, hwnd, None);
        let _ = PostMessageW(hwnd, WM_NULL, WPARAM(0), LPARAM(0));
        let _ = DestroyMenu(menu);
        command(hwnd, id.0 as usize);
    }
}

fn command(hwnd: HWND, id: usize) {
    match id {
        ID_GITHUB => open(GITHUB),
        ID_AUTOSTART => install::toggle_autostart(),
        ID_LOG => open(&data_dir().join("helper.log").to_string_lossy()),
        ID_AUTOUPDATE => update::toggle(),
        ID_CHECK => {
            update::RESULT.store(0, Ordering::SeqCst);
            ASKED_UPDATE.store(true, Ordering::SeqCst);
            update::check(true);
        }
        ID_RESTART => STOP.store(STOP_RESTART, Ordering::Relaxed),
        ID_QUIT => STOP.store(STOP_QUIT, Ordering::Relaxed),
        ID_UNINSTALL => {
            let text = wide(tr(
                "Remove the Azeradioth Helper?\n\nIt stops, no longer starts with Windows, and its files are deleted \
                 (including the exchange files in the addon folder). The addon itself stays installed; \
                 delete Interface\\AddOns\\Azeradioth to remove it too.",
                "Den Azeradioth Helper wirklich entfernen?\n\nEr wird beendet, startet nicht mehr mit Windows, und seine \
                 Dateien werden gelöscht (auch die Austauschdateien im Addon-Ordner). Das Addon selbst bleibt \
                 installiert; um es auch zu entfernen, lösche Interface\\AddOns\\Azeradioth.",
            ));
            let r = unsafe { MessageBoxW(hwnd, pcwstr(&text), w!("Azeradioth"), MB_YESNO | MB_ICONQUESTION) };
            if r == IDYES {
                STOP.store(STOP_UNINSTALL, Ordering::Relaxed);
            }
        }
        n if (ID_PLAYER..ID_PLAYER + players::KINDS.len()).contains(&n) => media::set_pref((n - ID_PLAYER) as u8),
        _ => {}
    }
}

unsafe extern "system" fn wndproc(hwnd: HWND, msg: u32, wp: WPARAM, lp: LPARAM) -> LRESULT {
    if msg == WM_TRAY {
        let ev = (lp.0 & 0xffff) as u32;
        if ev == WM_RBUTTONUP || ev == WM_LBUTTONUP || ev == WM_CONTEXTMENU {
            show_menu(hwnd);
        }
        return LRESULT(0);
    }
    if msg == WM_COMMAND {
        command(hwnd, wp.0 & 0xffff);
        return LRESULT(0);
    }
    let created = TRAY.with(|c| c.borrow().as_ref().map(|t| t.taskbar_created).unwrap_or(0));
    if created != 0 && msg == created {
        // Explorer restarted: put the icon back
        TRAY.with(|c| {
            if let Some(t) = c.borrow().as_ref() {
                add_icon(t);
            }
        });
        return LRESULT(0);
    }
    DefWindowProcW(hwnd, msg, wp, lp)
}
