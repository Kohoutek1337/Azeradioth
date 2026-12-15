#![cfg_attr(windows, windows_subsystem = "windows")]
#![cfg_attr(not(windows), allow(dead_code))]
//! Azeradioth Helper: connects WoW Forever and your music app. See docs/PROTOCOL.md.

#[macro_use]
mod log;
mod i18n;
mod link;
mod players;
mod proto;
mod updates;
#[cfg(windows)]
mod win;

#[cfg(windows)]
fn main() {
    win::main();
}

#[cfg(not(windows))]
fn main() {
    eprintln!("The Azeradioth Helper runs on Windows (macOS and Linux are planned).");
}
