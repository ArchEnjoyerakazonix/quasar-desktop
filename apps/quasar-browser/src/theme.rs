use crate::config::{user_css_path, web_user_css_path, BrowserConfig};
use std::fs;

fn parse_hex_rgb(hex: &str, fallback: (u8, u8, u8)) -> (u8, u8, u8) {
    let s = hex.trim().trim_start_matches('#');
    if s.len() != 6 {
        return fallback;
    }
    let r = u8::from_str_radix(&s[0..2], 16).unwrap_or(fallback.0);
    let g = u8::from_str_radix(&s[2..4], 16).unwrap_or(fallback.1);
    let b = u8::from_str_radix(&s[4..6], 16).unwrap_or(fallback.2);
    (r, g, b)
}

pub fn build_gtk_css(cfg: &BrowserConfig) -> String {
    let (tr, tg, tb) = parse_hex_rgb(
        &cfg.tint_color,
        if cfg.dark_mode { (14, 21, 34) } else { (242, 247, 255) },
    );
    let (ar, ag, ab) = parse_hex_rgb(&cfg.accent_color, (100, 210, 255));
    let op = cfg.glass_opacity.clamp(0.15, 0.95);
    let spec = cfg.specular_intensity.clamp(0.0, 1.0);
    let rad = cfg.corner_radius.clamp(6, 26);
    let inner_rad = rad.saturating_sub(4).max(6);

    let fg = if cfg.dark_mode {
        "rgba(245, 249, 255, 0.95)"
    } else {
        "rgba(13, 21, 32, 0.95)"
    };
    let fg_dim = if cfg.dark_mode {
        "rgba(220, 232, 248, 0.65)"
    } else {
        "rgba(30, 46, 68, 0.65)"
    };
    let pill_bg = if cfg.dark_mode {
        "rgba(255, 255, 255, 0.11)"
    } else {
        "rgba(255, 255, 255, 0.56)"
    };
    let pill_hover = if cfg.dark_mode {
        "rgba(255, 255, 255, 0.18)"
    } else {
        "rgba(255, 255, 255, 0.78)"
    };
    let sheen = (spec * 0.45).clamp(0.0, 0.42);
    let border_soft = (spec * 0.62).clamp(0.05, 0.75);
    let drawer_op = (op + 0.24).clamp(0.45, 0.92);

    let mut css = format!(
        r#"
window.glass-root {{
    background-color: transparent;
    color: {fg};
    font-family: "Inter", "SF Pro Text", "Adwaita Sans", sans-serif;
    font-size: 13px;
}}

.glass-shell {{
    background-color: transparent;
    border-radius: {rad}px;
}}

.glass-sidebar, .glass-topbar {{
    background-color: rgba({tr}, {tg}, {tb}, {op:.3});
    background-image: linear-gradient(180deg, rgba(255, 255, 255, {sheen:.3}) 0%, rgba(255, 255, 255, 0.0) 42%);
    border: 1px solid rgba(255, 255, 255, {spec:.3});
    border-radius: {rad}px;
    box-shadow: 0 8px 28px rgba(0, 0, 0, 0.28);
}}

.glass-web-frame {{
    border-radius: {rad}px;
    border: 1px solid rgba(255, 255, 255, {border_soft:.3});
    background-color: transparent;
    box-shadow: 0 8px 24px rgba(0, 0, 0, 0.22);
}}

.glass-drawer, .glass-palette {{
    background-color: rgba({tr}, {tg}, {tb}, {drawer_op:.3});
    background-image: linear-gradient(180deg, rgba(255, 255, 255, {sheen:.3}) 0%, rgba(255, 255, 255, 0.0) 35%);
    border: 1px solid rgba(255, 255, 255, {spec:.3});
    border-radius: {rad}px;
    box-shadow: 0 20px 56px rgba(0, 0, 0, 0.48);
    color: {fg};
}}

.glass-findbar {{
    background-color: rgba({tr}, {tg}, {tb}, {drawer_op:.3});
    border: 1px solid rgba(255, 255, 255, {spec:.3});
    border-radius: 999px;
    padding: 4px 10px;
    box-shadow: 0 10px 28px rgba(0, 0, 0, 0.35);
}}

.glass-pill {{
    background-color: {pill_bg};
    border: 1px solid rgba(255, 255, 255, {border_soft:.3});
    border-radius: 999px;
    color: {fg};
    padding: 4px 10px;
    transition: all 150ms cubic-bezier(0.2, 0.8, 0.2, 1);
}}

.glass-pill:hover {{
    background-color: {pill_hover};
}}

.glass-omnibar {{
    background-color: {pill_bg};
    border: 1px solid rgba(255, 255, 255, {border_soft:.3});
    border-radius: 999px;
    color: {fg};
    padding: 5px 12px;
    caret-color: rgba({ar}, {ag}, {ab}, 1.0);
    box-shadow: none;
    transition: all 150ms cubic-bezier(0.2, 0.8, 0.2, 1);
}}

.glass-omnibar:focus {{
    background-color: {pill_hover};
    border-color: rgba({ar}, {ag}, {ab}, 0.88);
    box-shadow: 0 0 0 2px rgba({ar}, {ag}, {ab}, 0.28);
}}

button.glass-btn {{
    background-color: {pill_bg};
    background-image: none;
    border: 1px solid rgba(255, 255, 255, {border_soft:.3});
    border-radius: 999px;
    color: {fg};
    padding: 4px 9px;
    min-height: 26px;
    min-width: 26px;
    box-shadow: none;
    transition: all 140ms cubic-bezier(0.2, 0.8, 0.2, 1);
}}

button.glass-btn:hover {{
    background-color: {pill_hover};
    border-color: rgba(255, 255, 255, {spec:.3});
}}

button.glass-btn-accent {{
    background-color: rgba({ar}, {ag}, {ab}, 0.26);
    background-image: none;
    border: 1px solid rgba({ar}, {ag}, {ab}, 0.65);
    border-radius: 999px;
    color: {fg};
    padding: 5px 12px;
    box-shadow: none;
}}

button.glass-btn-accent:hover {{
    background-color: rgba({ar}, {ag}, {ab}, 0.40);
}}

button.glass-icon {{
    background-color: transparent;
    background-image: none;
    border: 1px solid transparent;
    border-radius: 999px;
    color: {fg_dim};
    min-width: 26px;
    min-height: 26px;
    padding: 2px 5px;
    box-shadow: none;
    transition: all 130ms ease;
}}

button.glass-icon:hover {{
    background-color: {pill_bg};
    color: {fg};
}}

button.win-dot {{
    min-width: 13px;
    min-height: 13px;
    padding: 0;
    border-radius: 999px;
    border: 1px solid rgba(255, 255, 255, 0.28);
    box-shadow: none;
    background-image: none;
}}
button.win-close {{ background-color: #FF5F57; }}
button.win-min   {{ background-color: #FEBC2E; }}
button.win-max   {{ background-color: #28C840; }}

.tab-row {{
    border-radius: {inner_rad}px;
    padding: 5px 8px;
    border: 1px solid transparent;
    background-color: transparent;
    transition: all 140ms cubic-bezier(0.2, 0.8, 0.2, 1);
}}

.topbar-tab {{
    border-radius: 10px;
    padding: 3px 9px;
    min-height: 26px;
}}

.tab-row:hover {{
    background-color: {pill_bg};
    border-color: rgba(255, 255, 255, {border_soft:.3});
}}

.tab-row-active {{
    background-color: {pill_hover};
    background-image: linear-gradient(180deg, rgba(255, 255, 255, {sheen:.3}) 0%, rgba(255, 255, 255, 0.0) 60%);
    border: 1px solid rgba({ar}, {ag}, {ab}, 0.62);
    box-shadow: 0 2px 10px rgba({ar}, {ag}, {ab}, 0.16);
}}

.tab-row-suspended {{
    opacity: 0.62;
}}

.tab-row.drag-over, .ws-pill.drag-over {{
    border: 1.5px solid rgba({ar}, {ag}, {ab}, 0.95);
    background-color: rgba({ar}, {ag}, {ab}, 0.22);
}}

.ws-strip {{
    padding: 2px 2px;
}}

button.ws-pill {{
    background-color: {pill_bg};
    background-image: none;
    border: 1px solid rgba(255, 255, 255, {border_soft:.3});
    border-radius: 999px;
    color: {fg_dim};
    padding: 2px 8px;
    min-height: 22px;
    font-size: 11px;
    font-weight: 600;
    box-shadow: none;
    transition: all 140ms cubic-bezier(0.2, 0.8, 0.2, 1);
}}

button.ws-pill:hover {{
    background-color: {pill_hover};
    color: {fg};
}}

button.ws-pill-active {{
    background-color: rgba({ar}, {ag}, {ab}, 0.26);
    border-color: rgba({ar}, {ag}, {ab}, 0.72);
    color: {fg};
}}

.ws-dot {{
    min-width: 7px;
    min-height: 7px;
    border-radius: 999px;
}}

.tab-title {{
    color: {fg};
    font-size: 12.5px;
    font-weight: 500;
}}

.muted-label {{
    color: {fg_dim};
    font-size: 11px;
}}

.section-label {{
    color: {fg_dim};
    font-size: 10.5px;
    font-weight: 700;
    letter-spacing: 0.6px;
}}

.glass-card {{
    background-color: {pill_bg};
    border: 1px solid rgba(255, 255, 255, {border_soft:.3});
    border-radius: {inner_rad}px;
    padding: 10px;
}}

.glass-progress trough {{
    background-color: transparent;
    min-height: 2px;
    border: none;
}}

.glass-progress progress {{
    background-color: rgba({ar}, {ag}, {ab}, 0.92);
    border-radius: 999px;
    min-height: 2px;
}}

.palette-row {{
    border-radius: 10px;
    padding: 7px 10px;
    color: {fg};
    background-color: transparent;
    border: 1px solid transparent;
}}

.palette-row:selected, .palette-row:hover {{
    background-color: rgba({ar}, {ag}, {ab}, 0.22);
    border-color: rgba({ar}, {ag}, {ab}, 0.48);
}}

listbox.glass-list {{
    background-color: transparent;
}}

scrolledwindow, viewport {{
    background-color: transparent;
}}

switch {{
    background-color: {pill_bg};
    border: 1px solid rgba(255, 255, 255, {border_soft:.3});
    border-radius: 999px;
}}

switch:checked {{
    background-color: rgba({ar}, {ag}, {ab}, 0.85);
    border-color: rgba(255, 255, 255, 0.55);
}}

scale trough {{
    background-color: {pill_bg};
    border-radius: 999px;
    min-height: 5px;
}}

scale highlight {{
    background-color: rgba({ar}, {ag}, {ab}, 0.90);
    border-radius: 999px;
}}

scale slider {{
    background-color: #FFFFFF;
    border: 1px solid rgba(0, 0, 0, 0.2);
    border-radius: 999px;
    min-width: 15px;
    min-height: 15px;
}}
"#
    );

    if let Ok(user_css) = fs::read_to_string(user_css_path()) {
        if !user_css.trim().is_empty() {
            css.push_str("\n/* --- user.css --- */\n");
            css.push_str(&user_css);
        }
    }

    css
}

pub fn force_dark_web_css() -> &'static str {
    r#"
html {
    filter: invert(0.90) hue-rotate(180deg) !important;
    background-color: #11151d !important;
}
img, video, picture, canvas, iframe, svg image {
    filter: invert(1.0) hue-rotate(180deg) !important;
}
"#
}

pub fn load_web_user_css() -> Option<String> {
    let raw = fs::read_to_string(web_user_css_path()).ok()?;
    if raw.trim().is_empty() {
        None
    } else {
        Some(raw)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_build_gtk_css_contains_glass_tokens() {
        let cfg = BrowserConfig::default();
        let css = build_gtk_css(&cfg);
        assert!(css.contains(".glass-sidebar"));
        assert!(css.contains("rgba(14, 21, 34, 0.380)"));
        assert!(css.contains("border-radius: 18px"));
        assert!(css.contains("rgba(100, 210, 255,"));
    }
}
