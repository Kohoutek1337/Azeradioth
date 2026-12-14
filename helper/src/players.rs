//! Music apps: which one a Windows media session belongs to, its display name, and which
//! processes play its sound. Platform independent and unit tested.

/// Player choices, in the order the addon and the tray list them. 0 = automatic.
pub const KINDS: [&str; 7] = ["Automatic", "Spotify", "Apple Music", "Amazon Music", "TIDAL", "Deezer", "Browser"];
pub const AUTO: usize = 0;
pub const BROWSER: usize = 6;

const KEYWORDS: [&[&str]; 6] = [
    &["spotify"],
    &["applemusic", "apple", "itunes"],
    &["amazon"],
    &["tidal"],
    &["deezer"],
    &[],
];

/// Browser app ids (as Windows reports them) -> name and program.
const BROWSERS: [(&str, &str, &str); 7] = [
    ("chrome", "Chrome", "chrome.exe"),
    ("msedge", "Edge", "msedge.exe"),
    ("308046b0af4a39cb", "Firefox", "firefox.exe"),
    ("firefox", "Firefox", "firefox.exe"),
    ("opera", "Opera", "opera.exe"),
    ("brave", "Brave", "brave.exe"),
    ("vivaldi", "Vivaldi", "vivaldi.exe"),
];

fn alnum(s: &str) -> String {
    s.chars().filter(|c| c.is_ascii_alphanumeric()).collect::<String>().to_ascii_lowercase()
}

/// The last path element, without the package suffix ("Foo.Bar_8wek!App" -> "foo.bar_8wek").
fn core_id(aumid: &str) -> String {
    let a = aumid.to_ascii_lowercase();
    let a = a.rsplit(['\\', '/']).next().unwrap_or("").to_string();
    a.split('!').next().unwrap_or("").to_string()
}

fn browser(aumid: &str) -> Option<(&'static str, &'static str)> {
    let id = core_id(aumid);
    let id = id.trim_end_matches(".exe");
    BROWSERS.iter().find(|b| id == b.0 || id.starts_with(&format!("{}.", b.0))).map(|b| (b.1, b.2))
}

/// Which of KINDS a session belongs to (0 when it is none of the named ones).
pub fn kind_of(aumid: &str) -> usize {
    let a = alnum(aumid);
    for (i, words) in KEYWORDS.iter().enumerate() {
        if words.iter().any(|w| a.contains(w)) {
            return i + 1;
        }
    }
    if browser(aumid).is_some() {
        return BROWSER;
    }
    AUTO
}

/// A short name to show for a session.
pub fn display_name(aumid: &str) -> String {
    let k = kind_of(aumid);
    if k == BROWSER {
        return browser(aumid).map(|b| b.0.to_string()).unwrap_or_else(|| "Browser".into());
    }
    if k != AUTO {
        return KINDS[k].to_string();
    }
    // "Publisher.AppName_hash" -> "AppName", "C:\..\foo.exe" -> "foo"
    let id = aumid.rsplit(['\\', '/']).next().unwrap_or("");
    let id = id.split('!').next().unwrap_or("");
    let id = if id.to_ascii_lowercase().ends_with(".exe") { &id[..id.len() - 4] } else { id };
    let id = id.split('_').next().unwrap_or(id);
    let name = id.rsplit('.').next().unwrap_or(id);
    let mut out: String = name.chars().filter(|c| !c.is_control()).take(20).collect();
    if let Some(f) = out.get(0..1) {
        out = f.to_uppercase() + &out[1..];
    }
    if out.is_empty() { "Music".into() } else { out }
}

/// Does the process `exe` (file name, any case) with package family `pfn` play the sound of
/// the session `aumid`?
pub fn matches_process(aumid: &str, exe: &str, pfn: Option<&str>) -> bool {
    let exe = exe.to_ascii_lowercase();
    let a = aumid.to_ascii_lowercase();
    if let (Some((fam, _)), Some(p)) = (a.split_once('!'), pfn) {
        if fam == p.to_ascii_lowercase() {
            return true;
        }
    }
    let last = a.rsplit(['\\', '/']).next().unwrap_or("");
    if last.ends_with(".exe") {
        return last == exe;
    }
    if let Some((_, prog)) = browser(aumid) {
        return exe == prog;
    }
    let k = kind_of(aumid);
    if k != AUTO && k != BROWSER && kind_of(&exe) == k {
        return true;
    }
    let stem = alnum(exe.trim_end_matches(".exe"));
    let id = alnum(&core_id(aumid));
    stem.len() >= 4 && id.contains(&stem)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn kinds_and_names() {
        assert_eq!(kind_of("Spotify.exe"), 1);
        assert_eq!(kind_of("SpotifyAB.SpotifyMusic_zpdnekdrzrea0!Spotify"), 1);
        assert_eq!(kind_of("AppleInc.AppleMusicWin_nzyj5cx40ttqa!App"), 2);
        assert_eq!(kind_of("Amazon Music"), 3);
        assert_eq!(kind_of("TIDAL"), 4);
        assert_eq!(kind_of("Deezer.62021768415AF_q7m17pa7q8kj0!Deezer.Music"), 5);
        assert_eq!(kind_of("Chrome"), BROWSER);
        assert_eq!(kind_of("308046B0AF4A39CB"), BROWSER);
        assert_eq!(kind_of("MusicBee"), AUTO);
        assert_eq!(display_name("AppleInc.AppleMusicWin_nzyj5cx40ttqa!App"), "Apple Music");
        assert_eq!(display_name("MSEdge"), "Edge");
        assert_eq!(display_name("C:\\Program Files\\foobar2000\\foobar2000.exe"), "Foobar2000");
        assert_eq!(display_name("Microsoft.ZuneMusic_8wekyb3d8bbwe!Microsoft.ZuneMusic"), "ZuneMusic");
        assert_eq!(display_name("MusicBee"), "MusicBee");
    }

    #[test]
    fn processes() {
        assert!(matches_process("Spotify.exe", "Spotify.exe", None));
        assert!(!matches_process("Spotify.exe", "chrome.exe", None));
        let store = "SpotifyAB.SpotifyMusic_zpdnekdrzrea0!Spotify";
        assert!(matches_process(store, "spotify.exe", Some("spotifyab.spotifymusic_zpdnekdrzrea0")));
        let apple = "AppleInc.AppleMusicWin_nzyj5cx40ttqa!App";
        assert!(matches_process(apple, "AppleMusic.exe", Some("AppleInc.AppleMusicWin_nzyj5cx40ttqa")));
        assert!(matches_process("Amazon Music", "Amazon Music.exe", None));
        assert!(matches_process("Chrome", "chrome.exe", None));
        assert!(!matches_process("Chrome", "firefox.exe", None));
        assert!(matches_process("308046B0AF4A39CB", "firefox.exe", None));
        assert!(matches_process("MusicBee", "MusicBee.exe", None));
        assert!(!matches_process("MusicBee", "wow.exe", None));
        assert!(!matches_process(apple, "spotify.exe", Some("spotifyab.spotifymusic_zpdnekdrzrea0")));
    }
}
