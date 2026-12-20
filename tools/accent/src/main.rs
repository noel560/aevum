// aevum-accent: accent colors from the wallpaper.
//
//   aevum-accent <picture.ppm | ->
//   aevum-accent --cover <picture.ppm | ->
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
//
// --cover: the color a media card takes from a cover (shell/MediaPanel.qml). Not the accent rule
// (that one is for white text on the color): the cover's strongest hue, once for dark glass
// (light text on it) and once for light glass (dark text), each as light or dark as it may be
// with both text colors of that glass (Theme.qml txt and sub) at 4.8:1 or more, also when the card
// (86% or 95% cover at least) lets white or black through. Without a clear hue (dim, pale or soft
// covers), the cover's mean color. Prints
// {"dark":"#rrggbb","light":"#rrggbb"}, or {} for a gray cover (the card stays glass).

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

// The text colors of the glass (Theme.qml tones): title and icons, and the secondary line.
pub const DARK_TEXT: [&str; 2] = ["#f1f4ff", "#a9b2cc"];
pub const LIGHT_TEXT: [&str; 2] = ["#121a2b", "#4f5b76"];
// What the card's color keeps with both of them (WCAG AA is 4.5; a little room for rounding).
pub const COVER_CONTRAST: f64 = 4.8;
// The least the card covers with the color (MediaPanel, dark and light glass): the glass below
// can be anything, so the color is checked over white (dark glass) or black (light glass) at this
// cover. Light glass covers more: dark text needs a light color, and black shows through.
pub const COVER_ALPHA: [f64; 2] = [0.86, 0.95];

fn main() {
    let mut args: Vec<String> = std::env::args().skip(1).collect();
    let cover = args.first().map(|a| a == "--cover").unwrap_or(false);
    if cover {
        args.remove(0);
    }
    if args.len() != 1 {
        eprintln!("usage: aevum-accent [--cover] <picture.ppm | ->");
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
    if cover {
        match dominant(&pixels).or_else(|| average(&pixels)) {
            Some((hue, chroma)) => println!(
                "{{\"dark\":\"{}\",\"light\":\"{}\"}}",
                hex(cover_tint(hue, chroma, true)),
                hex(cover_tint(hue, chroma, false))
            ),
            None => println!("{{}}"),
        }
        return;
    }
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

/// Hue bins of the picture; None for a gray picture.
fn bins(pixels: &[[u8; 3]]) -> Option<[Bin; BINS]> {
    if pixels.is_empty() {
        return None;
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
    if colorful < pixels.len() as f64 * MIN_COLORFUL {
        return None;
    }
    Some(bins)
}

// A bin with half of each neighbor: a hue on the border of two bins is not split.
fn around(bins: &[Bin; BINS], i: usize, f: &dyn Fn(&Bin) -> f64) -> f64 {
    let before = &bins[(i + BINS - 1) % BINS];
    let after = &bins[(i + 1) % BINS];
    f(&bins[i]) + 0.5 * (f(before) + f(after))
}

/// The strongest hue of the picture (radians in OKLab) and its mean chroma; None when gray.
pub fn dominant(pixels: &[[u8; 3]]) -> Option<(f64, f64)> {
    let bins = bins(pixels)?;
    let total = pixels.len() as f64;
    let i = (0..BINS)
        .filter(|&i| around(&bins, i, &|bin| bin.count) >= total * MIN_AREA)
        .max_by(|&x, &y| around(&bins, x, &|b| b.weight).total_cmp(&around(&bins, y, &|b| b.weight)))?;
    let (a, b, weight) = (around(&bins, i, &|bin| bin.a), around(&bins, i, &|bin| bin.b), around(&bins, i, &|bin| bin.weight));
    Some((b.atan2(a), around(&bins, i, &|bin| bin.chroma) / weight))
}

// A cover whose mean color is closer to gray than this (OKLab chroma) is gray: no tint.
const GRAY_COVER: f64 = 0.012;

/// When no hue stands out (dominant() is for accents: it leaves out dim and pale pixels), the
/// cover's mean color: the hue from the mean weighted with each pixel's chroma, so the colored
/// parts lead; the strength from the plain mean, so only a cover that is gray as a whole has none.
pub fn average(pixels: &[[u8; 3]]) -> Option<(f64, f64)> {
    let (mut wa, mut wb, mut a, mut b, mut n) = (0.0, 0.0, 0.0, 0.0, 0.0);
    for p in pixels {
        let [l, pa, pb] = oklab([p[0] as f64 / 255.0, p[1] as f64 / 255.0, p[2] as f64 / 255.0]);
        // Almost black: the hue is noise.
        if l < 0.06 {
            continue;
        }
        let chroma = pa.hypot(pb);
        wa += pa * chroma;
        wb += pb * chroma;
        a += pa;
        b += pb;
        n += 1.0;
    }
    if n < pixels.len() as f64 * 0.1 || (a / n).hypot(b / n) < GRAY_COVER {
        return None;
    }
    Some((wb.atan2(wa), (a / n).hypot(b / n)))
}

/// The card's color for a cover hue: on dark glass (dark = true) the lightest, on light glass
/// the darkest color of the hue with which both text colors of that glass keep COVER_CONTRAST.
/// The chroma follows the cover's but stays moderate.
pub fn cover_tint(hue: f64, chroma: f64, dark: bool) -> [f64; 3] {
    // Paler on light glass: a loud pastel would shout behind dark text.
    let wanted = if dark { (chroma * 1.1).clamp(0.05, 0.15) } else { (chroma * 0.8).clamp(0.04, 0.09) };
    let texts: Vec<[f64; 3]> = (if dark { DARK_TEXT } else { LIGHT_TEXT }).iter().map(|t| parse_hex(t)).collect();
    let worst = if dark { 1.0 } else { 0.0 };
    let alpha = COVER_ALPHA[if dark { 0 } else { 1 }];
    let shown = |color: [f64; 3]| color.map(|c| c * alpha + worst * (1.0 - alpha));
    let fits = |color: [f64; 3]| texts.iter().all(|t| contrast(shown(color), *t) >= COVER_CONTRAST);
    let at = |l: f64| srgb([l, gamut_chroma(l, hue, wanted) * hue.cos(), gamut_chroma(l, hue, wanted) * hue.sin()]);
    // From the middle towards black (dark glass) or white (light glass) until both texts read.
    let mut l = 0.6;
    loop {
        let color = at(l);
        if fits(color) || !(0.02..=0.99).contains(&l) {
            return color;
        }
        l += if dark { -0.004 } else { 0.004 };
    }
}

fn parse_hex(text: &str) -> [f64; 3] {
    let v = u32::from_str_radix(text.trim_start_matches('#'), 16).unwrap_or(0);
    [(v >> 16) as f64 / 255.0, ((v >> 8) & 255) as f64 / 255.0, (v & 255) as f64 / 255.0]
}

/// Accent colors of the picture (sRGB, 0–1), the best first; empty for a gray picture.
pub fn colors(pixels: &[[u8; 3]]) -> Vec<[f64; 3]> {
    let Some(bins) = bins(pixels) else {
        return Vec::new();
    };
    let total = pixels.len() as f64;
    let around = |i: usize, f: &dyn Fn(&Bin) -> f64| -> f64 { around(&bins, i, f) };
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
    fn cover_colors_keep_both_texts_readable() {
        for degree in 0..360 {
            for chroma in [0.0, 0.03, 0.08, 0.15, 0.3] {
                for dark in [true, false] {
                    let worst = if dark { 1.0 } else { 0.0 };
                    let shown = back(&hex(cover_tint((degree as f64).to_radians(), chroma, dark)))
                        .map(|c| c * COVER_ALPHA[!dark as usize] + worst * (1.0 - COVER_ALPHA[!dark as usize]));
                    for text in if dark { DARK_TEXT } else { LIGHT_TEXT } {
                        let ratio = contrast(shown, back(text));
                        assert!(ratio >= 4.5, "{} with {text}: {ratio:.2}:1", hex(shown));
                    }
                }
            }
        }
    }

    #[test]
    fn dim_and_pale_covers_still_have_a_color() {
        // Too dark and too pale for an accent, but clearly tinted.
        for (color, deg) in [("#0e1222", 270.0), ("#efe9e1", 70.0), ("#1c0f0b", 40.0)] {
            let pixels = vec![rgb(color); 400];
            assert!(dominant(&pixels).is_none(), "{color} has an accent hue");
            let (hue, _) = average(&pixels).expect(color);
            assert!(hue_gap(hue.to_degrees().rem_euclid(360.0), deg) < 45.0, "{color}: {}", hue.to_degrees());
        }
        assert!(average(&vec![rgb("#7a7a7a"); 400]).is_none());
        assert!(average(&vec![rgb("#0b0b0b"); 400]).is_none());
    }

    #[test]
    fn cover_keeps_its_hue_and_gray_has_none() {
        let red = vec![rgb("#c0392b"); 400];
        let (hue, _) = dominant(&red).unwrap();
        for dark in [true, false] {
            assert!(hue_gap(hue_of(cover_tint(hue, 0.15, dark)), hue_of(back("#c0392b"))) < 12.0);
        }
        assert!(dominant(&vec![rgb("#808080"); 400]).is_none());
        let mut bw = vec![rgb("#000000"); 200];
        bw.extend(vec![rgb("#ffffff"); 200]);
        assert!(dominant(&bw).is_none());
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
