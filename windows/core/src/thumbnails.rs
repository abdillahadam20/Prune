//! The small picture Windows itself shows for a file. Only reads.

use std::path::Path;

/// Pixels in rows from the top left: red, green, blue and how solid.
#[derive(Clone, Debug, PartialEq)]
pub struct Thumbnail { pub width: u32, pub height: u32, pub pixels: Vec<u8> }

impl Thumbnail {
    /// Width and height in four bytes each, smallest first, and then the pixels.
    pub fn bytes(&self) -> Vec<u8> { [&self.width.to_le_bytes(), &self.height.to_le_bytes(), &self.pixels[..]].concat() }
}

/// None when Windows has no picture for it. The caller leaves out files kept in the cloud, which this would download.
#[cfg(windows)]
pub fn read(file: &Path, side: i32) -> Option<Thumbnail> {
    let file = file.to_path_buf();
    // Shell objects need a thread that is set up for them.
    std::thread::spawn(move || on_windows::read(&file, side)).join().ok()?
}

#[cfg(not(windows))]
pub fn read(_: &Path, _: i32) -> Option<Thumbnail> { None }

/// Windows keeps blue first and has already mixed in how solid a pixel is. Laid on white here.
#[cfg_attr(not(windows), allow(dead_code))]
fn on_white(pixels: &mut [u8]) {
    let is_solid = pixels.as_chunks::<4>().0.iter().all(|pixel| pixel[3] == 0);
    for pixel in pixels.as_chunks_mut::<4>().0 {
        let missing = if is_solid { 0 } else { 255 - pixel[3] };
        *pixel = [pixel[2].saturating_add(missing), pixel[1].saturating_add(missing), pixel[0].saturating_add(missing), 255];
    }
}

#[cfg(windows)]
mod on_windows {
    use super::{on_white, Path, Thumbnail};
    use windows::core::HSTRING;
    use windows::Win32::Foundation::SIZE;
    use windows::Win32::Graphics::Gdi::{CreateCompatibleDC, DeleteDC, DeleteObject, GetDIBits, GetObjectW, BITMAP, BITMAPINFO, BITMAPINFOHEADER, BI_RGB, DIB_RGB_COLORS, HBITMAP};
    use windows::Win32::System::Com::{CoInitializeEx, CoUninitialize, COINIT_APARTMENTTHREADED};
    use windows::Win32::UI::Shell::{IShellItemImageFactory, SHCreateItemFromParsingName, SIIGBF_THUMBNAILONLY};

    pub fn read(file: &Path, side: i32) -> Option<Thumbnail> {
        // SAFETY: undone below on this same thread, after everything made in between is gone.
        unsafe { CoInitializeEx(None, COINIT_APARTMENTTHREADED) }.ok().ok()?;
        let found = picture(file, side);
        unsafe { CoUninitialize() };
        found
    }

    fn picture(file: &Path, side: i32) -> Option<Thumbnail> {
        // SAFETY: plain calls on an object that lives until the end; the bitmap is given back exactly once.
        unsafe {
            // Windows does not read a path with '/' here.
            let item: IShellItemImageFactory = SHCreateItemFromParsingName(&HSTRING::from(file.to_string_lossy().replace('/', "\\")), None).ok()?;
            let bitmap = item.GetImage(SIZE { cx: side, cy: side }, SIIGBF_THUMBNAILONLY).ok()?;
            let found = pixels(bitmap);
            let _ = DeleteObject(bitmap.into());
            found
        }
    }

    fn pixels(bitmap: HBITMAP) -> Option<Thumbnail> {
        let mut about = BITMAP::default();
        // SAFETY: `about` is as large as it says.
        let known = unsafe { GetObjectW(bitmap.into(), size_of::<BITMAP>() as i32, Some((&raw mut about).cast())) };
        let (width, height) = (about.bmWidth, about.bmHeight.abs());
        if known == 0 || !(1..=1024).contains(&width) || !(1..=1024).contains(&height) { return None }
        let mut info = BITMAPINFO {
            bmiHeader: BITMAPINFOHEADER {
                biSize: size_of::<BITMAPINFOHEADER>() as u32, biWidth: width,
                // Below zero means from the top down.
                biHeight: -height,
                biPlanes: 1, biBitCount: 32, biCompression: BI_RGB.0, ..Default::default()
            },
            ..Default::default()
        };
        let mut pixels = vec![0u8; width as usize * height as usize * 4];
        // SAFETY: the buffer holds exactly the lines, the width and the 32 bits a pixel that `info` asks for.
        let lines = unsafe {
            let screen = CreateCompatibleDC(None);
            let lines = GetDIBits(screen, bitmap, 0, height as u32, Some(pixels.as_mut_ptr().cast()), &mut info, DIB_RGB_COLORS);
            let _ = DeleteDC(screen);
            lines
        };
        if lines != height { return None }
        on_white(&mut pixels);
        Some(Thumbnail { width: width as u32, height: height as u32, pixels })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lays_pixels_on_white() {
        let mut clear = vec![0, 0, 0, 0, 10, 20, 30, 255];
        on_white(&mut clear);
        assert_eq!(clear, [255, 255, 255, 255, 30, 20, 10, 255]);
        // Many pictures do not say how solid they are.
        let mut silent = vec![1, 2, 3, 0];
        on_white(&mut silent);
        assert_eq!(silent, [3, 2, 1, 255]);
        assert_eq!(Thumbnail { width: 1, height: 1, pixels: silent }.bytes(), [1, 0, 0, 0, 1, 0, 0, 0, 3, 2, 1, 255]);
    }

    #[cfg(windows)]
    #[test]
    fn reads_the_picture_of_a_real_file() {
        // A red square of 2 by 2, as a .bmp.
        let mut file = vec![b'B', b'M', 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 16, 0, 0, 0];
        file.extend([0; 16]);
        for _ in 0..2 { file.extend([0, 0, 255, 0, 0, 255, 0, 0]) }
        let path = std::env::temp_dir().join(format!("prune-thumbnail-{}.bmp", std::process::id()));
        std::fs::write(&path, file).unwrap();
        let picture = read(&path, 96).unwrap();
        std::fs::remove_file(&path).unwrap();
        assert_eq!(picture.pixels.len(), (picture.width * picture.height * 4) as usize);
        assert!(picture.pixels[0] > 200 && picture.pixels[1] < 60);
        assert_eq!(read(Path::new(r"C:\not here.bmp"), 96), None);
    }
}
