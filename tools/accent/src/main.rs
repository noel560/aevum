// aevum-accent: accent colors from the wallpaper.
//
//   aevum-accent <picture.ppm | ->
//
// Reads a small binary PPM (P6, the shell saves a copy of the drawn background with
// QImage), and prints one JSON line: {"colors":["#rrggbb",…]}, the best first, at most five.
// An empty list means the picture has no real color (gray, black and white, washed out): the
// shell keeps its default accent then.
//
// How: every pixel goes to OKLab. Grayish pixels are left out, the others are counted by hue
// (36 bins of 10°), weighted by their chroma, so a large area of a lively color wins over
// a few vivid specks and over a large dull area. The peaks give the hues; each becomes an
// accent: the same hue, a moderate chroma, and a lightness at which white text has a contrast
// of at least 4.5:1 (WCAG AA) and which still shows on the dark panels.

use std::io::Read;

const BINS: usize = 36;
// Below this chroma a pixel counts as gray.
const GRAY: f64 = 0.035;
// Less colored area than this (of all pixels): no accent from this picture.
const MIN_COLORFUL: f64 = 0.02;
// A hue needs at least this much of the picture, and this much of the best hue's score.
const MIN_AREA: f64 = 0.005;
const MIN_SCORE: f64 = 0.02;
const MAX_COLORS: usize = 5;
// Highest relative luminance of the accent: white on it stays above 4.5:1 (1.05 / 0.225 ≈ 4.67).
pub const MAX_LUMINANCE: f64 = 0.175;
// Lowest: below it the accent vanishes on the dark panels.
pub const MIN_LUMINANCE: f64 = 0.07;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.len() != 1 {
        eprintln!("usage: aevum-accent <picture.ppm | ->");
        std::process::exit(2);
    }
    let mut data = Vec::new();
    let read = if args[0] == "-" {
        std::io::stdin().read_to_end(&mut data).map(|_| ())
    } else {
        std::fs::File::open(&args[0]).and_then(|mut file| file.read_to_end(&mut data).map(|_| ()))
    };
    if let Err(error) = read {
        eprintln!("aevum-accent: {error}");
        std::process::exit(1);
    }
    let pixels = match parse_ppm(&data) {
        Some(pixels) => pixels,
        None => {
            eprintln!("aevum-accent: not a binary PPM picture");
            std::process::exit(1);
        }
    };
    let colors: Vec<String> = colors(&pixels).iter().map(|c| format!("\"{}\"", hex(*c))).collect();
    println!("{{\"colors\":[{}]}}", colors.join(","));
}

/// The pixels of a P6 picture with a maxval of 255 (what QImage writes) or less.
pub fn parse_ppm(data: &[u8]) -> Option<Vec<[u8; 3]>> {
    let mut at = 0;
    let mut fields = Vec::new();
    while fields.len() < 4 {
        // Whitespace and comments between the header fields.
        while at < data.len() && (data[at].is_ascii_whitespace() || data[at] == b'#') {
            if data[at] == b'#' {
                while at < data.len() && data[at] != b'\n' {
                    at += 1;
                }
            } else {
                at += 1;
            }
        }
        let start = at;
        while at < data.len() && !data[at].is_ascii_whitespace() && data[at] != b'#' {
            at += 1;
        }
        if start == at {
            return None;
        }
        fields.push(std::str::from_utf8(&data[start..at]).ok()?.to_string());
    }
    if fields[0] != "P6" {
        return None;
    }
    let width: usize = fields[1].parse().ok()?;
    let height: usize = fields[2].parse().ok()?;
    let max: usize = fields[3].parse().ok()?;
    if width == 0 || height == 0 || max == 0 || max > 255 || width.checked_mul(height)? > 4096 * 4096 {
        return None;
    }
    // One whitespace byte, then the samples.
    at += 1;
    let body = data.get(at..at + width * height * 3)?;
    Some(
        body.chunks_exact(3)
            .map(|p| {
                let scale = |v: u8| ((v as usize * 255 + max / 2) / max).min(255) as u8;
                [scale(p[0]), scale(p[1]), scale(p[2])]
            })
            .collect(),
    )
}

#[derive(Clone, Copy, Default)]
struct Bin {
    weight: f64,
    count: f64,
    a: f64,
    b: f64,
    chroma: f64,
}

/// Accent colors of the picture (sRGB, 0–1), the best first; empty for a gray picture.
pub fn colors(pixels: &[[u8; 3]]) -> Vec<[f64; 3]> {
    if pixels.is_empty() {
        return Vec::new();
    }
    let mut bins = [Bin::default(); BINS];
    let mut colorful = 0.0;
    for p in pixels {
        let [l, a, b] = oklab([p[0] as f64 / 255.0, p[1] as f64 / 255.0, p[2] as f64 / 255.0]);
        let chroma = a.hypot(b);
        // Near black the hue is noise.
        if chroma < GRAY || l < 0.15 {
            continue;
        }
        colorful += 1.0;
        let hue = b.atan2(a).to_degrees().rem_euclid(360.0);
        let bin = &mut bins[((hue / (360.0 / BINS as f64)) as usize).min(BINS - 1)];
        bin.weight += chroma;
        bin.count += 1.0;
        bin.a += a * chroma;
        bin.b += b * chroma;
        bin.chroma += chroma * chroma;
    }
    let total = pixels.len() as f64;
    if colorful < total * MIN_COLORFUL {
        return Vec::new();
    }
    let around = |i: usize, f: &dyn Fn(&Bin) -> f64| -> f64 {
        let before = &bins[(i + BINS - 1) % BINS];
        let after = &bins[(i + 1) % BINS];
        f(&bins[i]) + 0.5 * (f(before) + f(after))
    };
    let scores: Vec<f64> = (0..BINS).map(|i| around(i, &|bin| bin.weight)).collect();
    let mut taken = [false; BINS];
    let mut best = 0.0;
    let mut found: Vec<[f64; 3]> = Vec::new();
    while found.len() < MAX_COLORS {
        let Some(i) = (0..BINS)
            .filter(|&i| !taken[i])
            .max_by(|&x, &y| scores[x].total_cmp(&scores[y]))
        else {
            break;
        };
        let score = scores[i];
        if std::env::var_os("AEVUM_ACCENT_DEBUG").is_some() {
            eprintln!("bin {i} score {score:.2} area {:.4}", around(i, &|bin| bin.count) / total);
        }
        if score <= 0.0 || score < best * MIN_SCORE {
            break;
        }
        // Hues next to this one belong to it.
        for d in 0..=8 {
            taken[(i + BINS + d - 4) % BINS] = true;
        }
        if around(i, &|bin| bin.count) < total * MIN_AREA {
            continue;
        }
        if best == 0.0 {
            best = score;
        }
        let (a, b, weight) = (around(i, &|bin| bin.a), around(i, &|bin| bin.b), around(i, &|bin| bin.weight));
        let hue = b.atan2(a);
        let color = accent(hue, around(i, &|bin| bin.chroma) / weight);
        // Two hues can end up as nearly the same accent.
        let lab = oklab(color);
        if found.iter().all(|other| distance(oklab(*other), lab) > 0.06) {
            found.push(color);
        }
    }
    found
}

/// An accent of the hue (radians in OKLab): lively but not loud, white text readable on it.
pub fn accent(hue: f64, chroma: f64) -> [f64; 3] {
    let wanted = (chroma * 1.3).clamp(0.13, 0.2);
    let mut l = 0.72;
    let mut last = [0.0; 3];
    while l > 0.3 {
        let c = gamut_chroma(l, hue, wanted);
        last = srgb([l, c * hue.cos(), c * hue.sin()]);
        if luminance(last) <= MAX_LUMINANCE {
            break;
        }
        l -= 0.004;
    }
    last
}

/// The largest chroma up to `wanted` that sRGB can show at this lightness and hue.
fn gamut_chroma(l: f64, hue: f64, wanted: f64) -> f64 {
    let inside = |c: f64| {
        linear_rgb([l, c * hue.cos(), c * hue.sin()]).iter().all(|v| (-1e-6..=1.0 + 1e-6).contains(v))
    };
    if inside(wanted) {
        return wanted;
    }
    let (mut low, mut high) = (0.0, wanted);
    for _ in 0..24 {
        let middle = (low + high) / 2.0;
        if inside(middle) {
            low = middle;
        } else {
            high = middle;
        }
    }
    low
}

fn distance(x: [f64; 3], y: [f64; 3]) -> f64 {
    ((x[0] - y[0]).powi(2) + (x[1] - y[1]).powi(2) + (x[2] - y[2]).powi(2)).sqrt()
}

fn to_linear(c: f64) -> f64 {
    if c <= 0.04045 { c / 12.92 } else { ((c + 0.055) / 1.055).powf(2.4) }
}

fn from_linear(c: f64) -> f64 {
    let c = c.clamp(0.0, 1.0);
    if c <= 0.0031308 { c * 12.92 } else { 1.055 * c.powf(1.0 / 2.4) - 0.055 }
}

/// Relative luminance (WCAG) of an sRGB color given as 0–1.
pub fn luminance(rgb: [f64; 3]) -> f64 {
    0.2126 * to_linear(rgb[0]) + 0.7152 * to_linear(rgb[1]) + 0.0722 * to_linear(rgb[2])
}

/// WCAG contrast ratio of two colors.
pub fn contrast(x: [f64; 3], y: [f64; 3]) -> f64 {
    let (a, b) = (luminance(x), luminance(y));
    (a.max(b) + 0.05) / (a.min(b) + 0.05)
}

fn oklab(rgb: [f64; 3]) -> [f64; 3] {
    let [r, g, b] = rgb.map(to_linear);
    let l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b).cbrt();
    let m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b).cbrt();
    let s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b).cbrt();
    [
        0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
    ]
}

fn linear_rgb(lab: [f64; 3]) -> [f64; 3] {
    let [l, a, b] = lab;
    let l_ = (l + 0.3963377774 * a + 0.2158037573 * b).powi(3);
    let m_ = (l - 0.1055613458 * a - 0.0638541728 * b).powi(3);
    let s_ = (l - 0.0894841775 * a - 1.2914855480 * b).powi(3);
    [
        4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
        -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
        -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_,
    ]
}

fn srgb(lab: [f64; 3]) -> [f64; 3] {
    linear_rgb(lab).map(from_linear)
}

pub fn hex(rgb: [f64; 3]) -> String {
    let [r, g, b] = rgb.map(|c| (c.clamp(0.0, 1.0) * 255.0).round() as u8);
    format!("#{r:02x}{g:02x}{b:02x}")
}

#[cfg(test)]
mod tests {
    use super::*;

    fn rgb(text: &str) -> [u8; 3] {
        let v = u32::from_str_radix(text.trim_start_matches('#'), 16).unwrap();
        [(v >> 16) as u8, (v >> 8) as u8, v as u8]
    }

    fn back(text: &str) -> [f64; 3] {
        rgb(text).map(|c| c as f64 / 255.0)
    }

    fn hue_of(color: [f64; 3]) -> f64 {
        let [_, a, b] = oklab(color);
        b.atan2(a).to_degrees().rem_euclid(360.0)
    }

    fn hue_gap(x: f64, y: f64) -> f64 {
        let d = (x - y).rem_euclid(360.0);
        d.min(360.0 - d)
    }

    // What the shell would print, round-tripped through hex like the shell reads it.
    fn check(color: [f64; 3]) {
        let shown = back(&hex(color));
        let white = contrast(shown, [1.0; 3]);
        assert!(white >= 4.5, "{} has only {white:.2}:1 with white", hex(color));
        assert!(luminance(shown) >= MIN_LUMINANCE, "{} is too dark", hex(color));
    }

    #[test]
    fn every_hue_is_readable() {
        for degree in 0..360 {
            for chroma in [0.02, 0.08, 0.15, 0.3] {
                check(accent((degree as f64).to_radians(), chroma));
            }
        }
    }

    #[test]
    fn gray_pictures_give_nothing() {
        let gray: Vec<[u8; 3]> = (0..1000).map(|i| [(i % 256) as u8; 3]).collect();
        assert!(colors(&gray).is_empty());
        // Black and white with a hint of warmth (paper, old photo).
        let paper: Vec<[u8; 3]> = (0..1000).map(|i| if i % 2 == 0 { rgb("f4f1ea") } else { rgb("1a1918") }).collect();
        assert!(colors(&paper).is_empty());
        assert!(colors(&[]).is_empty());
    }

    #[test]
    fn one_color_gives_its_hue() {
        for color in ["d81b60", "2e7d32", "1565c0", "ff9800", "7b1fa2", "00acc1"] {
            let pixels = vec![rgb(color); 500];
            let found = colors(&pixels);
            assert_eq!(found.len(), 1, "{color}");
            check(found[0]);
            let gap = hue_gap(hue_of(found[0]), hue_of(back(color)));
            assert!(gap < 6.0, "{color} → {} drifted {gap:.1}°", hex(found[0]));
        }
    }

    #[test]
    fn larger_area_comes_first_and_specks_do_not_count() {
        // 70% blue, 25% orange, 0.2% pure red specks, the rest gray.
        let mut pixels = vec![rgb("3b6fb6"); 700];
        pixels.extend(vec![rgb("e08a2c"); 250]);
        pixels.extend(vec![rgb("ff0000"); 2]);
        pixels.extend(vec![rgb("808080"); 48]);
        let found = colors(&pixels);
        assert_eq!(found.len(), 2, "{:?}", found.iter().map(|c| hex(*c)).collect::<Vec<_>>());
        assert!(hue_gap(hue_of(found[0]), hue_of(back("3b6fb6"))) < 6.0);
        assert!(hue_gap(hue_of(found[1]), hue_of(back("e08a2c"))) < 6.0);
        found.iter().for_each(|c| check(*c));
    }

    #[test]
    fn lively_beats_dull() {
        // Equal areas: the vivid teal wins over the muted brown.
        let mut pixels = vec![rgb("8a7a66"); 500];
        pixels.extend(vec![rgb("00b3a4"); 500]);
        let found = colors(&pixels);
        assert!(hue_gap(hue_of(found[0]), hue_of(back("00b3a4"))) < 6.0);
    }

    #[test]
    fn reads_ppm() {
        let mut data = b"P6\n# made by a test\n2 1\n255\n".to_vec();
        data.extend([255, 0, 0, 0, 0, 255]);
        assert_eq!(parse_ppm(&data).unwrap(), vec![[255, 0, 0], [0, 0, 255]]);
        // Lower maxval is scaled.
        let mut low = b"P6 1 1 15 ".to_vec();
        low.extend([15, 0, 7]);
        assert_eq!(parse_ppm(&low).unwrap(), vec![[255, 0, 119]]);
        assert!(parse_ppm(b"P3\n1 1\n255\n1 2 3").is_none());
        assert!(parse_ppm(b"P6\n2 2\n255\n\x00\x00").is_none());
    }
}
