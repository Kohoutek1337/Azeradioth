/*
 * CozyTunes Helper 0.3.1
 * Tiny Windows companion for the CozyTunes WoW Forever addon.
 *
 *  - Sleeps until a WoW window (GxWindowClass) with the CozyTunes addon is running.
 *  - Reads the 16x4 pixel mark the addon draws in the bottom-left corner (only while WoW
 *    is the foreground window) and forwards Play/Pause, Next, Previous to Spotify Desktop.
 *  - Reads the current track from Spotify's window title and renders a now-playing card
 *    into <WoW>\Interface\AddOns\CozyTunes\Media\np_XX.tga once per second.
 *  - Installs itself to %LOCALAPPDATA%\CozyTunes and starts with Windows.
 *    Run with --uninstall to remove the autostart entry.
 */
#define WIN32_LEAN_AND_MEAN
#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#include <windows.h>
#include <shlobj.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>
#include <time.h>
#include <math.h>
#include <stdarg.h>
#include <stdlib.h>

#define VERSION_W   L"0.3.1"
#define VERSION_A   "0.3.1"
#define VERSION_NUM 301            /* major*10000 + minor*100 + patch */
#define SLOTS 60
#define IMG_W 1024
#define IMG_H 128
#define MUTEX_NAME L"Local\\CozyTunesHelper_Instance"
#define QUIT_NAME  L"Local\\CozyTunesHelper_Quit"
#define RUN_KEY    L"Software\\Microsoft\\Windows\\CurrentVersion\\Run"
#define RUN_VALUE  L"CozyTunesHelper"

#define CMD_PLAYPAUSE 1
#define CMD_NEXT      2
#define CMD_PREV      3

static HANDLE g_quit;
static wchar_t g_addonDir[MAX_PATH];

/* ------------------------------------------------------------------ utils */

static int parse_version(const char *s)
{
    int a = 0, b = 0, c = 0;
    if (sscanf(s, "%d.%d.%d", &a, &b, &c) < 1) return 0;
    return a * 10000 + b * 100 + c;
}

static int file_exists(const wchar_t *p)
{
    DWORD a = GetFileAttributesW(p);
    return a != INVALID_FILE_ATTRIBUTES && !(a & FILE_ATTRIBUTE_DIRECTORY);
}

static void path_join(wchar_t *out, const wchar_t *a, const wchar_t *b)
{
    _snwprintf(out, MAX_PATH, L"%ls\\%ls", a, b);
    out[MAX_PATH - 1] = 0;
}

/* Write a file atomically: tmp + rename, so WoW never sees half a file. */
static int write_atomic(const wchar_t *path, const void *data, DWORD len)
{
    wchar_t tmp[MAX_PATH];
    _snwprintf(tmp, MAX_PATH, L"%ls.tmp", path);
    HANDLE h = CreateFileW(tmp, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (h == INVALID_HANDLE_VALUE) return 0;
    DWORD w = 0;
    BOOL ok = WriteFile(h, data, len, &w, NULL) && w == len;
    CloseHandle(h);
    if (!ok) { DeleteFileW(tmp); return 0; }
    for (int i = 0; i < 5; i++) {
        if (MoveFileExW(tmp, path, MOVEFILE_REPLACE_EXISTING)) return 1;
        Sleep(5);   /* WoW may be reading the old file right now */
    }
    DeleteFileW(tmp);
    return 0;
}

/* --------------------------------------------------------------- log */

static void install_paths(wchar_t *dir, wchar_t *exe);

/* %LOCALAPPDATA%\CozyTunes\helper.log, restarted when it grows past 512 KB */
static void logf_(const char *fmt, ...)
{
    wchar_t dir[MAX_PATH], exe[MAX_PATH], path[MAX_PATH];
    install_paths(dir, exe);
    CreateDirectoryW(dir, NULL);
    path_join(path, dir, L"helper.log");
    WIN32_FILE_ATTRIBUTE_DATA fa;
    const wchar_t *mode = L"ab";
    if (GetFileAttributesExW(path, GetFileExInfoStandard, &fa) && fa.nFileSizeLow > 512 * 1024) mode = L"wb";
    FILE *f = _wfopen(path, mode);
    if (!f) return;
    SYSTEMTIME st;
    GetLocalTime(&st);
    fprintf(f, "%04d-%02d-%02d %02d:%02d:%02d  ", st.wYear, st.wMonth, st.wDay, st.wHour, st.wMinute, st.wSecond);
    va_list ap;
    va_start(ap, fmt);
    vfprintf(f, fmt, ap);
    va_end(ap);
    fputs("\r\n", f);
    fclose(f);
}

/* wide -> UTF-8 for the log (static buffers, max 4 per line) */
static const char *u8(const wchar_t *w)
{
    static char buf[4][600];
    static int i;
    i = (i + 1) & 3;
    if (!WideCharToMultiByte(CP_UTF8, 0, w, -1, buf[i], sizeof(buf[i]), NULL, NULL)) buf[i][0] = 0;
    return buf[i];
}

/* ------------------------------------------------------------- install */

static void install_paths(wchar_t *dir, wchar_t *exe)
{
    wchar_t base[MAX_PATH];
    if (FAILED(SHGetFolderPathW(NULL, CSIDL_LOCAL_APPDATA, NULL, 0, base)))
        GetTempPathW(MAX_PATH, base);
    path_join(dir, base, L"CozyTunes");
    path_join(exe, dir, L"CozyTunesHelper.exe");
}

static void stop_running_instance(void)
{
    HANDLE e = OpenEventW(EVENT_MODIFY_STATE, FALSE, QUIT_NAME);
    if (e) { SetEvent(e); CloseHandle(e); }
    for (int i = 0; i < 60; i++) {
        HANDLE m = OpenMutexW(SYNCHRONIZE, FALSE, MUTEX_NAME);
        if (!m) break;
        CloseHandle(m);
        Sleep(100);
    }
}

static int launch(const wchar_t *exe, const wchar_t *args)
{
    wchar_t cmd[MAX_PATH * 2];
    _snwprintf(cmd, MAX_PATH * 2, L"\"%ls\" %ls", exe, args ? args : L"");
    cmd[MAX_PATH * 2 - 1] = 0;
    STARTUPINFOW si = { sizeof(si) };
    PROCESS_INFORMATION pi;
    if (!CreateProcessW(exe, cmd, NULL, NULL, FALSE, DETACHED_PROCESS, NULL, NULL, &si, &pi))
        return 0;
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    return 1;
}

static int do_install(const wchar_t *self, int silent)
{
    wchar_t dir[MAX_PATH], exe[MAX_PATH];
    install_paths(dir, exe);
    logf_("install %s from %s (silent=%d)", VERSION_A, u8(self), silent);
    stop_running_instance();
    CreateDirectoryW(dir, NULL);

    /* remember the addon folder: <addon>\Helper\CozyTunesHelper.exe */
    {
        wchar_t addon[MAX_PATH], toc[MAX_PATH];
        wcsncpy(addon, self, MAX_PATH - 1);
        addon[MAX_PATH - 1] = 0;
        for (int up = 0; up < 2; up++) {
            wchar_t *sl = wcsrchr(addon, L'\\');
            if (sl) *sl = 0;
        }
        path_join(toc, addon, L"CozyTunes.toc");
        if (file_exists(toc)) {
            wchar_t cfg[MAX_PATH];
            path_join(cfg, dir, L"addon_path.txt");
            char a8[MAX_PATH * 3];
            int n = WideCharToMultiByte(CP_UTF8, 0, addon, -1, a8, sizeof(a8), NULL, NULL);
            if (n > 1) write_atomic(cfg, a8, (DWORD)(n - 1));
            logf_("addon folder remembered: %s", u8(addon));
        } else {
            logf_("not started from an addon folder (no %s)", u8(toc));
        }
    }

    int copied = 0;
    for (int i = 0; i < 25 && !copied; i++) {
        copied = CopyFileW(self, exe, FALSE);
        if (!copied) Sleep(200);
    }
    if (!copied) {
        logf_("copy to %s failed, error %lu", u8(exe), GetLastError());
        if (!silent)
            MessageBoxW(NULL, L"CozyTunes Helper could not be installed (copy failed).",
                        L"CozyTunes", MB_ICONERROR);
        return 1;
    }

    HKEY k;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, RUN_KEY, 0, NULL, 0, KEY_SET_VALUE, NULL, &k, NULL) == ERROR_SUCCESS) {
        wchar_t val[MAX_PATH + 4];
        _snwprintf(val, MAX_PATH + 4, L"\"%ls\"", exe);
        val[MAX_PATH + 3] = 0;
        RegSetValueExW(k, RUN_VALUE, 0, REG_SZ, (const BYTE *)val, (DWORD)((wcslen(val) + 1) * sizeof(wchar_t)));
        RegCloseKey(k);
    }

    launch(exe, NULL);
    if (!silent)
        MessageBoxW(NULL,
            L"CozyTunes Helper " VERSION_W L" is installed and running.\n\n"
            L"It starts with Windows by itself and only wakes up while WoW is running.\n"
            L"Play something in Spotify Desktop and type /reload in WoW.\n\n"
            L"To remove it: run CozyTunesHelper.exe --uninstall",
            L"CozyTunes", MB_ICONINFORMATION);
    return 0;
}

static int do_uninstall(void)
{
    wchar_t dir[MAX_PATH], exe[MAX_PATH];
    install_paths(dir, exe);
    stop_running_instance();
    HKEY k;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, RUN_KEY, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) {
        RegDeleteValueW(k, RUN_VALUE);
        RegCloseKey(k);
    }
    DeleteFileW(exe);
    RemoveDirectoryW(dir);
    MessageBoxW(NULL, L"CozyTunes Helper was stopped and removed from autostart.",
                L"CozyTunes", MB_ICONINFORMATION);
    return 0;
}

/* ------------------------------------------------------------ WoW lookup */

static int addon_dir_ok(const wchar_t *dir)
{
    wchar_t toc[MAX_PATH];
    path_join(toc, dir, L"CozyTunes.toc");
    return file_exists(toc);
}

/* Addon folder from the WoW process path (works with several WoW installs). */
static int addon_dir_for_window(HWND w, wchar_t *out, DWORD *err)
{
    DWORD pid = 0;
    *err = 0;
    GetWindowThreadProcessId(w, &pid);
    HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!p) { *err = GetLastError(); return 0; }
    wchar_t img[MAX_PATH];
    DWORD n = MAX_PATH;
    BOOL ok = QueryFullProcessImageNameW(p, 0, img, &n);
    if (!ok) *err = GetLastError();
    CloseHandle(p);
    if (!ok) return 0;
    wchar_t *slash = wcsrchr(img, L'\\');
    if (!slash) return 0;
    *slash = 0;
    _snwprintf(out, MAX_PATH, L"%ls\\Interface\\AddOns\\CozyTunes", img);
    out[MAX_PATH - 1] = 0;
    if (addon_dir_ok(out)) return 1;
    *err = ERROR_FILE_NOT_FOUND;
    return 0;
}

/* Addon folder remembered at install time. */
static int saved_addon_dir(wchar_t *out)
{
    wchar_t dir[MAX_PATH], exe[MAX_PATH], cfg[MAX_PATH];
    install_paths(dir, exe);
    path_join(cfg, dir, L"addon_path.txt");
    FILE *f = _wfopen(cfg, L"rb");
    if (!f) return 0;
    char a8[MAX_PATH * 3] = { 0 };
    fread(a8, 1, sizeof(a8) - 1, f);
    fclose(f);
    if (!MultiByteToWideChar(CP_UTF8, 0, a8, -1, out, MAX_PATH)) return 0;
    return addon_dir_ok(out);
}

static int is_wow_window(HWND w, wchar_t *cls, wchar_t *title)
{
    cls[0] = title[0] = 0;
    GetClassNameW(w, cls, 128);
    GetWindowTextW(w, title, 256);
    if (wcscmp(cls, L"GxWindowClass") == 0 || wcscmp(cls, L"GxWindowClassD3d") == 0) return 1;
    if (wcsncmp(title, L"World of Warcraft", 17) == 0 && IsWindowVisible(w)) return 1;
    return 0;
}

typedef struct { HWND found; int logged; } FindCtx;
static unsigned g_lastFindLog;

static BOOL CALLBACK enum_wow(HWND w, LPARAM lp)
{
    FindCtx *c = (FindCtx *)lp;
    wchar_t cls[128], title[256];
    if (!is_wow_window(w, cls, title)) return TRUE;
    DWORD err = 0;
    int ok = addon_dir_for_window(w, g_addonDir, &err);
    int verbose = GetTickCount() - g_lastFindLog > 60000;
    if (verbose) {
        logf_("WoW window: class=%s title=%s -> %s (error %lu)", u8(cls), u8(title),
              ok ? u8(g_addonDir) : "addon folder not found via process", err);
        c->logged = 1;
    }
    if (ok) { c->found = w; return FALSE; }
    if (!c->found && saved_addon_dir(g_addonDir)) {
        if (verbose) logf_("using remembered addon folder %s", u8(g_addonDir));
        c->found = w;        /* keep looking for an exact match */
    }
    return TRUE;
}

static BOOL CALLBACK enum_diag(HWND w, LPARAM lp)
{
    (void)lp;
    wchar_t cls[128] = { 0 }, title[256] = { 0 };
    GetClassNameW(w, cls, 128);
    GetWindowTextW(w, title, 256);
    if (wcsstr(title, L"Warcraft") || wcsstr(title, L"WoW") || wcsstr(cls, L"Gx"))
        logf_("  candidate? class=%s title=%s visible=%d", u8(cls), u8(title), IsWindowVisible(w) ? 1 : 0);
    return TRUE;
}

static HWND find_wow(void)
{
    FindCtx c = { NULL, 0 };
    wchar_t keep[MAX_PATH];
    EnumWindows(enum_wow, (LPARAM)&c);
    if (c.found && !addon_dir_ok(g_addonDir) && saved_addon_dir(keep)) wcscpy(g_addonDir, keep);
    if (c.logged) g_lastFindLog = GetTickCount();
    static DWORD lastDiag;
    if (!c.found && (!lastDiag || GetTickCount() - lastDiag > 60000)) {
        logf_("no WoW window with CozyTunes found, windows that look related:");
        EnumWindows(enum_diag, 0);
        lastDiag = GetTickCount();
    }
    return c.found;
}

/* A newer helper shipped with the addon? Hand over to it. */
static int maybe_update(void)
{
    wchar_t helperDir[MAX_PATH], verFile[MAX_PATH], exe[MAX_PATH];
    path_join(helperDir, g_addonDir, L"Helper");
    path_join(verFile, helperDir, L"version.txt");
    path_join(exe, helperDir, L"CozyTunesHelper.exe");
    FILE *f = _wfopen(verFile, L"rb");
    if (!f) return 0;
    char buf[32] = { 0 };
    fread(buf, 1, sizeof(buf) - 1, f);
    fclose(f);
    if (parse_version(buf) > VERSION_NUM && file_exists(exe)) {
        logf_("newer helper %s in addon folder, handing over", buf);
        return launch(exe, L"--update");
    }
    return 0;
}

/* ---------------------------------------------------------- Spotify state */

typedef struct {
    int running;
    int playing;
    wchar_t artist[256];
    wchar_t title[256];
} Track;

static HWND g_spotify;
static Track g_track;

/* Spotify's main window: any top-level window of Spotify.exe whose title is either
   "Artist - Title" (playing) or starts with "Spotify" (paused). Class names change
   between Spotify versions, so they only decide the fallback. */
typedef struct { HWND best; int score; int diag; } SpotCtx;

static BOOL CALLBACK enum_spotify(HWND w, LPARAM lp)
{
    SpotCtx *c = (SpotCtx *)lp;
    wchar_t title[512];
    if (GetWindowTextW(w, title, 512) == 0) return TRUE;
    DWORD pid = 0;
    GetWindowThreadProcessId(w, &pid);
    HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!p) return TRUE;
    wchar_t img[MAX_PATH];
    DWORD n = MAX_PATH;
    BOOL ok = QueryFullProcessImageNameW(p, 0, img, &n);
    CloseHandle(p);
    if (!ok) return TRUE;
    const wchar_t *name = wcsrchr(img, L'\\');
    name = name ? name + 1 : img;
    if (_wcsicmp(name, L"Spotify.exe") != 0) return TRUE;

    wchar_t cls[128] = { 0 };
    GetClassNameW(w, cls, 128);
    if (c->diag)
        logf_("  Spotify window: class=%s title=%s visible=%d", u8(cls), u8(title), IsWindowVisible(w) ? 1 : 0);
    int score = 0;
    if (wcsstr(title, L" - ")) score = 3;
    else if (wcsncmp(title, L"Spotify", 7) == 0) score = 2;
    else if (wcsncmp(cls, L"Chrome_WidgetWin", 16) == 0 && IsWindowVisible(w)) score = 1;
    if (score > c->score) { c->score = score; c->best = w; }
    return TRUE;
}

static void update_spotify(int force_search)
{
    static DWORD lastSearch;
    if (g_spotify && !IsWindow(g_spotify)) g_spotify = NULL;
    if (!g_spotify && (force_search || GetTickCount() - lastSearch > 3000)) {
        lastSearch = GetTickCount();
        static DWORD lastDiag;
        SpotCtx c = { NULL, 0, 0 };
        c.diag = !lastDiag || GetTickCount() - lastDiag > 60000;
        if (c.diag) { logf_("looking for Spotify:"); lastDiag = GetTickCount(); }
        EnumWindows(enum_spotify, (LPARAM)&c);
        g_spotify = c.best;
        if (g_spotify) {
            wchar_t t[256];
            GetWindowTextW(g_spotify, t, 256);
            logf_("Spotify found: %s", u8(t));
        } else if (c.diag) {
            logf_("Spotify not found");
        }
    }
    if (!g_spotify) {
        g_track.running = 0;
        g_track.playing = 0;
        return;
    }
    wchar_t t[512];
    if (GetWindowTextW(g_spotify, t, 512) == 0) { g_spotify = NULL; g_track.running = 0; return; }
    g_track.running = 1;
    if (wcsncmp(t, L"Spotify", 7) == 0) {          /* "Spotify", "Spotify Free", "Spotify Premium" = paused */
        g_track.playing = 0;                         /* keep last known track */
        return;
    }
    g_track.playing = 1;
    wchar_t *sep = wcsstr(t, L" - ");
    if (sep) {
        *sep = 0;
        wcsncpy(g_track.artist, t, 255);
        wcsncpy(g_track.title, sep + 3, 255);
    } else {
        g_track.artist[0] = 0;
        wcsncpy(g_track.title, t, 255);
    }
    g_track.artist[255] = g_track.title[255] = 0;
}

static void send_command(int cmd)
{
    WORD app = cmd == CMD_NEXT ? APPCOMMAND_MEDIA_NEXTTRACK
             : cmd == CMD_PREV ? APPCOMMAND_MEDIA_PREVIOUSTRACK
             : APPCOMMAND_MEDIA_PLAY_PAUSE;
    update_spotify(1);
    if (g_spotify) {
        DWORD_PTR r;
        SendMessageTimeoutW(g_spotify, WM_APPCOMMAND, (WPARAM)g_spotify, MAKELPARAM(0, app),
                            SMTO_ABORTIFHUNG, 300, &r);
        return;
    }
    /* No Spotify: fall back to system media keys (works with most players). */
    WORD vk = cmd == CMD_NEXT ? VK_MEDIA_NEXT_TRACK : cmd == CMD_PREV ? VK_MEDIA_PREV_TRACK : VK_MEDIA_PLAY_PAUSE;
    INPUT in[2] = { 0 };
    in[0].type = in[1].type = INPUT_KEYBOARD;
    in[0].ki.wVk = in[1].ki.wVk = vk;
    in[0].ki.dwFlags = KEYEVENTF_EXTENDEDKEY;
    in[1].ki.dwFlags = KEYEVENTF_EXTENDEDKEY | KEYEVENTF_KEYUP;
    SendInput(2, in, sizeof(INPUT));
}

/* -------------------------------------------------------------- pixel mark */

#define MARK_W 18
#define MARK_H 3
static HDC g_markDC;
static HBITMAP g_markBmp;
static unsigned char *g_markBits;

static void mark_init(void)
{
    BITMAPINFO bi = { 0 };
    bi.bmiHeader.biSize = sizeof(bi.bmiHeader);
    bi.bmiHeader.biWidth = MARK_W;
    bi.bmiHeader.biHeight = -MARK_H;         /* top-down */
    bi.bmiHeader.biPlanes = 1;
    bi.bmiHeader.biBitCount = 32;
    bi.bmiHeader.biCompression = BI_RGB;
    g_markDC = CreateCompatibleDC(NULL);
    g_markBmp = CreateDIBSection(g_markDC, &bi, DIB_RGB_COLORS, (void **)&g_markBits, NULL, 0);
    SelectObject(g_markDC, g_markBmp);
}

/*
 * Mark: 6 cells of 3x3 physical pixels in the bottom-left corner, shown only for a
 * moment after a button press. Very dark colors: cell 0 = "low" reference, cell 1 =
 * "high" reference, cells 2..5 = command, sequence high, sequence low, checksum
 * (one bit per color channel). Bits are read relative to the two references, so
 * gamma/brightness settings don't matter.
 */
static const unsigned char *cell_px(int i)
{
    return g_markBits + (1 * MARK_W + 3 * i + 1) * 4;     /* row 1, cell center */
}

static int close_to(int a, int b) { return a - b < 7 && b - a < 7; }

static int decode_cell(int i, const unsigned char *lo, const unsigned char *hi, int *ok)
{
    const unsigned char *p = cell_px(i);
    int v = 0;
    for (int c = 0; c < 3; c++) {              /* BGR in memory: c=2 is red = bit 2 */
        if (close_to(p[c], hi[c])) v |= 1 << c;
        else if (!close_to(p[c], lo[c])) *ok = 0;
    }
    return v;
}

/* Returns the command (1..3) when a new sequence number appears, else 0. */
static int poll_mark(HWND wow, int *lastSeq)
{
    RECT rc;
    if (!GetClientRect(wow, &rc) || rc.bottom < 8) return 0;
    POINT p = { 0, rc.bottom };
    ClientToScreen(wow, &p);
    HDC screen = GetDC(NULL);
    BOOL got = BitBlt(g_markDC, 0, 0, MARK_W, MARK_H, screen, p.x, p.y - MARK_H, SRCCOPY);
    ReleaseDC(NULL, screen);
    if (!got) return 0;
    GdiFlush();

    const unsigned char *lo = cell_px(0), *hi = cell_px(1);
    for (int c = 0; c < 3; c++) {
        if (hi[c] < lo[c] + 10 || lo[c] > 100) return 0;       /* no mark on screen */
        if (lo[c] > lo[0] + 2 || lo[0] > lo[c] + 2 || hi[c] > hi[0] + 2 || hi[0] > hi[c] + 2) return 0;  /* gray refs */
    }
    int ok = 1;
    int cmd = decode_cell(2, lo, hi, &ok);
    int sh  = decode_cell(3, lo, hi, &ok);
    int sl  = decode_cell(4, lo, hi, &ok);
    int chk = decode_cell(5, lo, hi, &ok);
    if (!ok || chk != ((cmd ^ sh ^ sl ^ 5) & 7) || cmd < 1 || cmd > 3) return 0;
    int seq = sh * 8 + sl;
    if (seq == *lastSeq) return 0;
    *lastSeq = seq;
    logf_("command %d (seq %d, levels %d/%d)", cmd, seq, lo[0], hi[0]);
    return cmd;
}

/* ------------------------------------------------------------- rendering */
/*
 * Atlas per slot (1024x128, white with alpha, tinted by the addon):
 *   y   0.. 36  title            (x 0..1024)
 *   y  36.. 64  artist
 *   y  64.. 92  one line: "Title  -  Artist" (artist half transparent)
 *   y  92..128  icons, 36x36 each: x 0 = play/pause button (shows the action),
 *               x 36,72,108,144 = 4 animation frames of the state icon
 */
#define ROW_TITLE  0
#define ROW_ARTIST 36
#define ROW_LINE   64
#define ROW_ICONS  92
#define ICON       36
#define TEXT_MAX   1016

#define TGA_SIZE (18 + IMG_W * IMG_H * 4)
static unsigned char *g_tga;
static HDC g_imgDC;
static HBITMAP g_imgBmp;
static unsigned char *g_img;     /* BGRA, top-down */
static HFONT g_fTitle, g_fArtist, g_fLineT, g_fLineA;
static char g_fontKey[32] = "";

typedef struct { const char *key; const wchar_t *regular; const wchar_t *bold; int boldWeight; } FontChoice;
static const FontChoice FONTS[] = {
    { "segoe",       L"Segoe UI",          L"Segoe UI Semibold",  FW_SEMIBOLD },
    { "bahnschrift", L"Bahnschrift",       L"Bahnschrift",        FW_SEMIBOLD },
    { "georgia",     L"Georgia",           L"Georgia",            FW_BOLD },
    { "palatino",    L"Palatino Linotype", L"Palatino Linotype",  FW_BOLD },
    { "trebuchet",   L"Trebuchet MS",      L"Trebuchet MS",       FW_BOLD },
    { "consolas",    L"Consolas",          L"Consolas",           FW_BOLD },
    { "chat",        L"Arial Narrow",      L"Arial Narrow",       FW_BOLD },
};

static int CALLBACK font_found(const LOGFONTW *lf, const TEXTMETRICW *tm, DWORD type, LPARAM lp)
{
    (void)lf; (void)tm; (void)type;
    *(int *)lp = 1;
    return 0;
}

static int font_installed(const wchar_t *face)
{
    LOGFONTW lf = { 0 };
    lf.lfCharSet = DEFAULT_CHARSET;
    wcsncpy(lf.lfFaceName, face, LF_FACESIZE - 1);
    int found = 0;
    HDC dc = GetDC(NULL);
    EnumFontFamiliesExW(dc, &lf, font_found, (LPARAM)&found, 0);
    ReleaseDC(NULL, dc);
    return found;
}

/* Arial Narrow (WoW's chat font) ships with Office, not Windows: fall back to a condensed Arial. */
static HFONT mkfont(int px, int weight, const wchar_t *face)
{
    int width = 0;
    if (wcscmp(face, L"Arial Narrow") == 0) {
        static int narrow = -1;
        if (narrow < 0) narrow = font_installed(L"Arial Narrow");
        if (!narrow) { face = L"Arial"; width = px * 36 / 100; }
    }
    return CreateFontW(-px, width, 0, 0, weight, 0, 0, 0, DEFAULT_CHARSET, OUT_TT_PRECIS, 0,
                       ANTIALIASED_QUALITY, 0, face);
}

static void load_fonts(const char *key)
{
    const FontChoice *f = &FONTS[0];
    for (size_t i = 0; i < sizeof(FONTS) / sizeof(FONTS[0]); i++)
        if (strcmp(FONTS[i].key, key) == 0) f = &FONTS[i];
    if (strcmp(g_fontKey, f->key) == 0 && g_fTitle) return;
    if (g_fTitle) { DeleteObject(g_fTitle); DeleteObject(g_fArtist); DeleteObject(g_fLineT); DeleteObject(g_fLineA); }
    g_fTitle  = mkfont(29, f->boldWeight, f->bold);
    g_fArtist = mkfont(23, FW_NORMAL,    f->regular);
    g_fLineT  = mkfont(23, f->boldWeight, f->bold);
    g_fLineA  = mkfont(23, FW_NORMAL,    f->regular);
    strncpy(g_fontKey, f->key, sizeof(g_fontKey) - 1);
    logf_("font: %s", f->key);
}

/* The addon's font choice lives in WTF\Account\*\SavedVariables\CozyTunes.lua
   (WoW writes it on /reload and logout). Newest file wins. */
static void read_font_setting(void)
{
    static DWORD lastCheck;
    static FILETIME lastWrite;
    if (lastCheck && GetTickCount() - lastCheck < 5000) return;
    lastCheck = GetTickCount();

    wchar_t root[MAX_PATH], pattern[MAX_PATH], best[MAX_PATH] = { 0 };
    wcsncpy(root, g_addonDir, MAX_PATH - 1);
    root[MAX_PATH - 1] = 0;
    for (int up = 0; up < 3; up++) {                       /* ...\Interface\AddOns\CozyTunes -> WoW dir */
        wchar_t *sl = wcsrchr(root, L'\\');
        if (sl) *sl = 0;
    }
    _snwprintf(pattern, MAX_PATH, L"%ls\\WTF\\Account\\*", root);
    WIN32_FIND_DATAW fd;
    HANDLE h = FindFirstFileW(pattern, &fd);
    if (h == INVALID_HANDLE_VALUE) return;
    FILETIME bestTime = { 0, 0 };
    do {
        if (!(fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) || fd.cFileName[0] == L'.') continue;
        wchar_t p[MAX_PATH];
        _snwprintf(p, MAX_PATH, L"%ls\\WTF\\Account\\%ls\\SavedVariables\\CozyTunes.lua", root, fd.cFileName);
        WIN32_FILE_ATTRIBUTE_DATA fa;
        if (GetFileAttributesExW(p, GetFileExInfoStandard, &fa) && CompareFileTime(&fa.ftLastWriteTime, &bestTime) > 0) {
            bestTime = fa.ftLastWriteTime;
            wcscpy(best, p);
        }
    } while (FindNextFileW(h, &fd));
    FindClose(h);
    if (!best[0] || CompareFileTime(&bestTime, &lastWrite) == 0) return;
    lastWrite = bestTime;

    FILE *f = _wfopen(best, L"rb");
    if (!f) return;
    static char *buf;
    if (!buf) buf = (char *)malloc(65536);
    if (!buf) { fclose(f); return; }
    size_t n = fread(buf, 1, 65535, f);
    fclose(f);
    buf[n] = 0;
    const char *k = strstr(buf, "[\"font\"] = \"");
    char key[32] = "segoe";
    if (k) {
        k += 12;
        size_t i = 0;
        while (k[i] && k[i] != '"' && i < sizeof(key) - 1) { key[i] = k[i]; i++; }
        key[i] = 0;
    }
    load_fonts(key);
}

static void render_init(void)
{
    BITMAPINFO bi = { 0 };
    bi.bmiHeader.biSize = sizeof(bi.bmiHeader);
    bi.bmiHeader.biWidth = IMG_W;
    bi.bmiHeader.biHeight = -IMG_H;
    bi.bmiHeader.biPlanes = 1;
    bi.bmiHeader.biBitCount = 32;
    bi.bmiHeader.biCompression = BI_RGB;
    g_imgDC = CreateCompatibleDC(NULL);
    g_imgBmp = CreateDIBSection(g_imgDC, &bi, DIB_RGB_COLORS, (void **)&g_img, NULL, 0);
    SelectObject(g_imgDC, g_imgBmp);
    SetBkMode(g_imgDC, TRANSPARENT);
    g_tga = (unsigned char *)malloc(TGA_SIZE);
    load_fonts("segoe");
}

/* Coverage-based antialiased shapes (4x4 subsamples), drawn as gray levels. */
typedef int (*inside_fn)(float x, float y, const float *a);

static int in_rrect(float x, float y, const float *a)   /* x0,y0,x1,y1,r */
{
    if (x < a[0] || x > a[2] || y < a[1] || y > a[3]) return 0;
    float cx = x < a[0] + a[4] ? a[0] + a[4] : (x > a[2] - a[4] ? a[2] - a[4] : x);
    float cy = y < a[1] + a[4] ? a[1] + a[4] : (y > a[3] - a[4] ? a[3] - a[4] : y);
    float dx = x - cx, dy = y - cy;
    return dx * dx + dy * dy <= a[4] * a[4];
}

static int in_tri(float x, float y, const float *a)    /* x0,y0,x1,y1,x2,y2 */
{
    float d1 = (x - a[2]) * (a[1] - a[3]) - (a[0] - a[2]) * (y - a[3]);
    float d2 = (x - a[4]) * (a[3] - a[5]) - (a[2] - a[4]) * (y - a[5]);
    float d3 = (x - a[0]) * (a[5] - a[1]) - (a[4] - a[0]) * (y - a[1]);
    int neg = (d1 < 0) || (d2 < 0) || (d3 < 0);
    int pos = (d1 > 0) || (d2 > 0) || (d3 > 0);
    return !(neg && pos);
}

static void fill_shape(inside_fn fn, const float *a, int bx0, int by0, int bx1, int by1, int level)
{
    if (bx0 < 0) bx0 = 0;
    if (by0 < 0) by0 = 0;
    if (bx1 > IMG_W) bx1 = IMG_W;
    if (by1 > IMG_H) by1 = IMG_H;
    for (int y = by0; y < by1; y++)
        for (int x = bx0; x < bx1; x++) {
            int cov = 0;
            for (int sy = 0; sy < 4; sy++)
                for (int sx = 0; sx < 4; sx++)
                    cov += fn(x + (sx + 0.5f) / 4.0f, y + (sy + 0.5f) / 4.0f, a);
            if (!cov) continue;
            unsigned char *p = g_img + (y * IMG_W + x) * 4;
            int v = level * cov / 16;
            if (v > p[0]) p[0] = p[1] = p[2] = (unsigned char)v;
        }
}

static void rrect(float x0, float y0, float x1, float y1, float rad, int level)
{
    float a[5] = { x0, y0, x1, y1, rad };
    fill_shape(in_rrect, a, (int)x0, (int)y0, (int)x1 + 1, (int)y1 + 1, level);
}

static void tri(float x0, float y0, float x1, float y1, float x2, float y2, int level)
{
    float a[6] = { x0, y0, x1, y1, x2, y2 };
    float mnx = fminf(x0, fminf(x1, x2)), mxx = fmaxf(x0, fmaxf(x1, x2));
    float mny = fminf(y0, fminf(y1, y2)), mxy = fmaxf(y0, fmaxf(y1, y2));
    fill_shape(in_tri, a, (int)mnx - 1, (int)mny - 1, (int)mxx + 2, (int)mxy + 2, level);
}

/* Draw text in gray `level`, returns the drawn width. */
static int text_at(HFONT f, int level, const wchar_t *s, int x, int y0, int y1, int maxX)
{
    if (!s || !s[0] || x >= maxX) return 0;
    SelectObject(g_imgDC, f);
    SetTextColor(g_imgDC, RGB(level, level, level));
    RECT r = { x, y0, maxX, y1 };
    RECT m = r;
    DrawTextW(g_imgDC, s, -1, &m, DT_SINGLELINE | DT_NOPREFIX | DT_CALCRECT);
    DrawTextW(g_imgDC, s, -1, &r, DT_SINGLELINE | DT_NOPREFIX | DT_VCENTER | DT_LEFT | DT_END_ELLIPSIS);
    int w = m.right - m.left;
    return x + w > maxX ? maxX - x : w;
}

static void icon_play(int ox, int oy)
{
    tri(ox + 11, oy + 7, ox + 11, oy + 29, ox + 29, oy + 18, 255);
}

static void icon_pause(int ox, int oy, int level)
{
    rrect(ox + 9, oy + 7, ox + 15, oy + 29, 1.5f, level);
    rrect(ox + 21, oy + 7, ox + 27, oy + 29, 1.5f, level);
}

static void render_atlas(void)
{
    memset(g_img, 0, IMG_W * IMG_H * 4);

    const wchar_t *title, *artist;
    if (!g_track.running) {
        title = L"Spotify is not running";
        artist = L"Open Spotify Desktop";
    } else if (g_track.title[0]) {
        title = g_track.title;
        artist = g_track.artist;
    } else {
        title = L"Nothing playing";
        artist = L"Press play to start";
    }

    text_at(g_fTitle, 255, title, 2, ROW_TITLE, ROW_ARTIST, TEXT_MAX);
    text_at(g_fArtist, 255, artist, 2, ROW_ARTIST, ROW_LINE, TEXT_MAX);
    int x = 2 + text_at(g_fLineT, 255, title, 2, ROW_LINE, ROW_ICONS, TEXT_MAX * 7 / 10);
    if (artist && artist[0]) {
        x += text_at(g_fLineA, 150, L"  \x2013  ", x, ROW_LINE, ROW_ICONS, TEXT_MAX);
        text_at(g_fLineA, 170, artist, x, ROW_LINE, ROW_ICONS, TEXT_MAX);
    }
    GdiFlush();

    /* play/pause button: shows what a click will do */
    if (g_track.running && g_track.playing) icon_pause(0, ROW_ICONS, 255);
    else icon_play(0, ROW_ICONS);

    /* state icon, 4 animation frames */
    static const int H[4][4] = { { 10, 20, 14, 24 }, { 18, 12, 24, 10 }, { 24, 16, 10, 18 }, { 14, 24, 18, 12 } };
    for (int f = 0; f < 4; f++) {
        int ox = ICON * (f + 1), oy = ROW_ICONS;
        if (g_track.running && g_track.playing) {
            for (int i = 0; i < 4; i++)
                rrect(ox + 6 + i * 7, oy + 30 - H[f][i], ox + 10 + i * 7, oy + 30, 1.5f, 255);
        } else if (g_track.running) {
            icon_pause(ox, oy, 150);
        } else {
            for (int i = 0; i < 4; i++)
                rrect(ox + 6 + i * 7, oy + 27, ox + 10 + i * 7, oy + 30, 1.5f, 110);
        }
    }

    /* gray -> white with alpha */
    for (int i = 0; i < IMG_W * IMG_H; i++) {
        unsigned char *p = g_img + i * 4;
        unsigned char a = p[0] > p[1] ? p[0] : p[1];
        if (p[2] > a) a = p[2];
        p[0] = p[1] = p[2] = 255;
        p[3] = a;
    }
}

static unsigned slot_hash(void)
{
    unsigned h = 2166136261u;
    const unsigned *w = (const unsigned *)g_img;
    for (int i = 0; i < IMG_W * IMG_H; i++) h = (h ^ w[i]) * 16777619u;
    return h ? h : 1;
}

static unsigned g_slotHash[SLOTS];

/* 32-bit uncompressed TGA, bottom-left origin. */

static int write_slot(int slot)
{
    unsigned h = slot_hash();
    if (g_slotHash[slot] == h) return 1;     /* file already holds this image */
    wchar_t path[MAX_PATH];
    _snwprintf(path, MAX_PATH, L"%ls\\Media\\np_%02d.tga", g_addonDir, slot);
    memset(g_tga, 0, 18);
    g_tga[2] = 2;
    g_tga[12] = IMG_W & 255; g_tga[13] = IMG_W >> 8;
    g_tga[14] = IMG_H & 255; g_tga[15] = IMG_H >> 8;
    g_tga[16] = 32;
    g_tga[17] = 8;
    for (int y = 0; y < IMG_H; y++)
        memcpy(g_tga + 18 + (size_t)y * IMG_W * 4, g_img + (size_t)(IMG_H - 1 - y) * IMG_W * 4, IMG_W * 4);
    int ok = write_atomic(path, g_tga, TGA_SIZE);
    if (ok) g_slotHash[slot] = h;
    static DWORD lastErr;
    if (!ok && GetTickCount() - lastErr > 10000) {
        logf_("could not write %s (error %lu)", u8(path), GetLastError());
        lastErr = GetTickCount();
    }
    return ok;
}

static void blank_slots(void)
{
    unsigned char t[18 + 8 * 8 * 4] = { 0 };
    t[2] = 2; t[12] = 8; t[14] = 8; t[16] = 32; t[17] = 8;
    for (int i = 0; i < SLOTS; i++) {
        wchar_t path[MAX_PATH];
        _snwprintf(path, MAX_PATH, L"%ls\\Media\\np_%02d.tga", g_addonDir, i);
        write_atomic(path, t, sizeof(t));
    }
}

/* ------------------------------------------------------ chat + info files */
/*
 * chat_NN.tga (1024x32): "Title - Artist" in the chat font with a baked shadow,
 *   white on transparent, written once per new track (NN = track serial % 20).
 * ia_XX.tga / ib_XX.tga (per slot, empty pixels): the addon cannot read pixels, but it
 *   can read an image's size. ia = (text width) x 16, ib = (8 * (serial % 20 + 1)) x 8.
 *   Ratios keep it independent of UI scale.
 */
#define CHAT_W 1024
#define CHAT_H 32
#define CHAT_FILES 20

static HDC g_chatDC;
static HBITMAP g_chatBmp;
static unsigned char *g_chat, *g_chatMask, *g_zero;
static HFONT g_fChat;
static unsigned g_serial;
static int g_chatW = 8;
static wchar_t g_lastKey[600];
static int g_infoA[SLOTS], g_infoB[SLOTS];

static int write_tga(const wchar_t *path, int w, int h, const unsigned char *topDown)
{
    size_t size = 18 + (size_t)w * h * 4;
    unsigned char *buf = (unsigned char *)calloc(1, size);
    if (!buf) return 0;
    buf[2] = 2;
    buf[12] = w & 255; buf[13] = (unsigned char)(w >> 8);
    buf[14] = h & 255; buf[15] = (unsigned char)(h >> 8);
    buf[16] = 32; buf[17] = 8;
    if (topDown)
        for (int y = 0; y < h; y++)
            memcpy(buf + 18 + (size_t)y * w * 4, topDown + (size_t)(h - 1 - y) * w * 4, (size_t)w * 4);
    int ok = write_atomic(path, buf, (DWORD)size);
    free(buf);
    return ok;
}

static void chat_init(void)
{
    BITMAPINFO bi = { 0 };
    bi.bmiHeader.biSize = sizeof(bi.bmiHeader);
    bi.bmiHeader.biWidth = CHAT_W;
    bi.bmiHeader.biHeight = -CHAT_H;
    bi.bmiHeader.biPlanes = 1;
    bi.bmiHeader.biBitCount = 32;
    bi.bmiHeader.biCompression = BI_RGB;
    g_chatDC = CreateCompatibleDC(NULL);
    g_chatBmp = CreateDIBSection(g_chatDC, &bi, DIB_RGB_COLORS, (void **)&g_chat, NULL, 0);
    SelectObject(g_chatDC, g_chatBmp);
    SetBkMode(g_chatDC, TRANSPARENT);
    g_chatMask = (unsigned char *)malloc(CHAT_W * CHAT_H);
    g_zero = (unsigned char *)calloc(1, CHAT_W * 16 * 4);
    g_fChat = mkfont(24, FW_NORMAL, L"Arial Narrow");
}

static void render_chat(void)
{
    wchar_t s[600];
    if (g_track.artist[0])
        _snwprintf(s, 600, L"%ls  \x2013  %ls", g_track.title, g_track.artist);
    else
        _snwprintf(s, 600, L"%ls", g_track.title);
    s[599] = 0;

    memset(g_chat, 0, CHAT_W * CHAT_H * 4);
    SelectObject(g_chatDC, g_fChat);
    SetTextColor(g_chatDC, RGB(255, 255, 255));
    RECT m = { 0, 0, CHAT_W, CHAT_H };
    DrawTextW(g_chatDC, s, -1, &m, DT_SINGLELINE | DT_NOPREFIX | DT_CALCRECT);
    RECT r = { 1, 1, CHAT_W - 4, CHAT_H - 2 };
    DrawTextW(g_chatDC, s, -1, &r, DT_SINGLELINE | DT_NOPREFIX | DT_VCENTER | DT_LEFT | DT_END_ELLIPSIS);
    GdiFlush();

    for (int i = 0; i < CHAT_W * CHAT_H; i++) {
        const unsigned char *p = g_chat + i * 4;
        unsigned char a = p[0] > p[1] ? p[0] : p[1];
        g_chatMask[i] = p[2] > a ? p[2] : a;
    }
    for (int y = 0; y < CHAT_H; y++)
        for (int x = 0; x < CHAT_W; x++) {
            int ta = g_chatMask[y * CHAT_W + x];
            int sa = (x >= 2 && y >= 2) ? g_chatMask[(y - 2) * CHAT_W + x - 2] * 4 / 5 : 0;
            int a = ta + sa * (255 - ta) / 255;
            unsigned char *p = g_chat + (y * CHAT_W + x) * 4;
            unsigned char c = (unsigned char)(a ? 255 * ta / a : 0);
            p[0] = p[1] = p[2] = c;
            p[3] = (unsigned char)a;
        }
    int w = (int)(m.right - m.left) + 4;
    g_chatW = w < 8 ? 8 : (w > CHAT_W - 4 ? CHAT_W - 4 : w);
}

/* New track? Render its chat line and bump the serial (only for real tracks). */
static void track_tick(void)
{
    if (!g_track.running || !g_track.title[0]) return;
    wchar_t key[600];
    _snwprintf(key, 600, L"%ls\x01%ls", g_track.title, g_track.artist);
    key[599] = 0;
    if (wcscmp(key, g_lastKey) == 0) return;
    wcscpy(g_lastKey, key);
    g_serial++;
    render_chat();
    wchar_t path[MAX_PATH];
    _snwprintf(path, MAX_PATH, L"%ls\\Media\\chat_%02u.tga", g_addonDir, g_serial % CHAT_FILES);
    if (!write_tga(path, CHAT_W, CHAT_H, g_chat))
        logf_("could not write %s (error %lu)", u8(path), GetLastError());
}

static void write_info(int slot)
{
    wchar_t path[MAX_PATH];
    int wa = g_chatW, wb = 8 * (int)(g_serial % CHAT_FILES + 1);
    if (g_infoA[slot] != wa) {
        _snwprintf(path, MAX_PATH, L"%ls\\Media\\ia_%02d.tga", g_addonDir, slot);
        if (write_tga(path, wa, 16, g_zero)) g_infoA[slot] = wa;
    }
    if (g_infoB[slot] != wb) {
        _snwprintf(path, MAX_PATH, L"%ls\\Media\\ib_%02d.tga", g_addonDir, slot);
        if (write_tga(path, wb, 8, g_zero)) g_infoB[slot] = wb;
    }
}

static void blank_info(void)
{
    for (int i = 0; i < SLOTS; i++) {
        wchar_t path[MAX_PATH];
        _snwprintf(path, MAX_PATH, L"%ls\\Media\\ia_%02d.tga", g_addonDir, i);
        write_tga(path, 8, 8, g_zero);
        _snwprintf(path, MAX_PATH, L"%ls\\Media\\ib_%02d.tga", g_addonDir, i);
        write_tga(path, 8, 8, g_zero);
    }
}

static void write_status(void)
{
    wchar_t path[MAX_PATH];
    path_join(path, g_addonDir, L"HelperStatus.lua");
    char buf[256];
    int n = snprintf(buf, sizeof(buf),
        "-- Written by the CozyTunes Helper while WoW is running. Do not edit.\r\n"
        "CozyTunesHelperStatus = { version = \"%s\", heartbeat = %lld }\r\n",
        VERSION_A, (long long)time(NULL));
    write_atomic(path, buf, (DWORD)n);
}

/* ------------------------------------------------------------ main loop */

static void run_active(HWND wow)
{
    int lastSeq = -1, first = 1;
    time_t lastSec = 0, lastStatus = 0;
    DWORD refreshAt = 0;

    logf_("active: writing to %s", u8(g_addonDir));
    memset(g_slotHash, 0, sizeof(g_slotHash));
    memset(g_infoA, 0, sizeof(g_infoA));
    memset(g_infoB, 0, sizeof(g_infoB));
    g_lastKey[0] = 0;                               /* announce the current song again */
    write_status();
    lastStatus = time(NULL);

    while (WaitForSingleObject(g_quit, 40) != WAIT_OBJECT_0) {
        if (!IsWindow(wow)) break;

        if (GetForegroundWindow() == wow) {
            int cmd = poll_mark(wow, &lastSeq);
            if (cmd) {
                send_command(cmd);
                refreshAt = GetTickCount() + 250;   /* show the result in the next image */
            }
        }

        time_t now = time(NULL);
        int refresh = refreshAt && (int)(GetTickCount() - refreshAt) >= 0;
        if (now != lastSec || refresh) {
            if (refresh) refreshAt = 0;
            update_spotify(refresh);
            read_font_setting();
            track_tick();
            render_atlas();
            if (first) {                            /* fill the slot WoW shows right now, too */
                write_slot((int)(now % SLOTS));
                first = 0;
            }
            write_slot((int)((now + 1) % SLOTS));
            write_info((int)((now + 1) % SLOTS));
            lastSec = now;
        }
        if (now - lastStatus >= 30) {
            write_status();
            lastStatus = now;
        }
    }
    blank_slots();
    blank_info();
    logf_("WoW closed or helper stopped, sleeping");
}

static int run_helper(void)
{
    HANDLE mtx = CreateMutexW(NULL, FALSE, MUTEX_NAME);
    if (GetLastError() == ERROR_ALREADY_EXISTS) return 0;
    g_quit = CreateEventW(NULL, TRUE, FALSE, QUIT_NAME);
    mark_init();
    render_init();
    chat_init();
    logf_("helper %s started", VERSION_A);

    while (WaitForSingleObject(g_quit, 2000) != WAIT_OBJECT_0) {
        HWND wow = find_wow();
        if (!wow) continue;
        if (maybe_update()) break;          /* newer helper takes over */
        run_active(wow);
    }
    logf_("helper exits");
    CloseHandle(g_quit);
    CloseHandle(mtx);
    return 0;
}

int WINAPI wWinMain(HINSTANCE hi, HINSTANCE hp, PWSTR cmdLine, int show)
{
    (void)hi; (void)hp; (void)show;
    /* physical pixels on every monitor */
    HMODULE u = GetModuleHandleW(L"user32.dll");
    typedef BOOL (WINAPI *SetCtx)(HANDLE);
    SetCtx setCtx = u ? (SetCtx)(void *)GetProcAddress(u, "SetProcessDpiAwarenessContext") : NULL;
    if (!setCtx || !setCtx((HANDLE)-4 /* PER_MONITOR_AWARE_V2 */)) SetProcessDPIAware();

    if (cmdLine && wcsstr(cmdLine, L"--uninstall")) return do_uninstall();

    wchar_t self[MAX_PATH], dir[MAX_PATH], exe[MAX_PATH];
    GetModuleFileNameW(NULL, self, MAX_PATH);
    install_paths(dir, exe);
    if (_wcsicmp(self, exe) != 0)
        return do_install(self, cmdLine && wcsstr(cmdLine, L"--update") != NULL);
    return run_helper();
}
