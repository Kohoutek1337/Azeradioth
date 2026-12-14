//! Reading the addon's pixel strip from the bottom-left corner of the WoW window.

use crate::proto::{self, Message};
use std::ffi::c_void;
use windows::Win32::Foundation::{HWND, POINT, RECT};
use windows::Win32::Graphics::Gdi::{
    BitBlt, ClientToScreen, CreateCompatibleDC, CreateDIBSection, GdiFlush, GetDC, ReleaseDC, SelectObject, BITMAPINFO,
    BITMAPINFOHEADER, BI_RGB, DIB_RGB_COLORS, HDC, SRCCOPY,
};
use windows::Win32::UI::WindowsAndMessaging::GetClientRect;

const CELL: i32 = 3;
const CELLS: i32 = 64;
const W: i32 = CELL * CELLS;
const H: i32 = CELL;

pub struct Strip {
    dc: HDC,
    bits: *mut u8,
}

impl Strip {
    pub fn new() -> Option<Strip> {
        unsafe {
            let bi = BITMAPINFO {
                bmiHeader: BITMAPINFOHEADER {
                    biSize: std::mem::size_of::<BITMAPINFOHEADER>() as u32,
                    biWidth: W,
                    biHeight: -H,
                    biPlanes: 1,
                    biBitCount: 32,
                    biCompression: BI_RGB.0,
                    ..Default::default()
                },
                ..Default::default()
            };
            let dc = CreateCompatibleDC(HDC::default());
            let mut bits: *mut c_void = std::ptr::null_mut();
            let bmp = CreateDIBSection(dc, &bi, DIB_RGB_COLORS, &mut bits, None, 0).ok()?;
            SelectObject(dc, bmp);
            Some(Strip { dc, bits: bits as *mut u8 })
        }
    }

    fn px(&self, cell: i32) -> [u8; 3] {
        let x = cell * CELL + CELL / 2;
        let y = CELL / 2;
        let off = ((y * W + x) * 4) as usize;
        unsafe { [*self.bits.add(off), *self.bits.add(off + 1), *self.bits.add(off + 2)] } // B, G, R
    }

    /// The message currently shown, if any.
    pub fn read(&self, wow: HWND) -> Option<Message> {
        unsafe {
            let mut rc = RECT::default();
            GetClientRect(wow, &mut rc).ok()?;
            if rc.bottom < 8 {
                return None;
            }
            let mut p = POINT { x: 0, y: rc.bottom };
            let _ = ClientToScreen(wow, &mut p);
            let screen = GetDC(HWND::default());
            let ok = BitBlt(self.dc, 0, 0, W, H, screen, p.x, p.y - H, SRCCOPY);
            ReleaseDC(HWND::default(), screen);
            ok.ok()?;
            let _ = GdiFlush();
        }
        let (lo, hi) = (self.px(0), self.px(1));
        for c in 0..3 {
            let (l, h) = (lo[c] as i32, hi[c] as i32);
            if h < l + 10 || l > 100 || (l - lo[0] as i32).abs() > 2 || (h - hi[0] as i32).abs() > 2 {
                return None;
            }
        }
        let near = |a: u8, b: u8| (a as i32 - b as i32).abs() < 7;
        let mut cells = Vec::with_capacity(CELLS as usize);
        'outer: for i in 2..CELLS {
            let p = self.px(i);
            let mut v = 0u8;
            // memory order is B, G, R; red carries the high bit
            for (c, bit) in [(2usize, 4u8), (1, 2), (0, 1)] {
                if near(p[c], hi[c]) {
                    v |= bit;
                } else if !near(p[c], lo[c]) {
                    break 'outer;
                }
            }
            cells.push(v);
        }
        proto::decode_message(&cells)
    }
}
