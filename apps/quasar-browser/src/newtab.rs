use crate::config::{Bookmark, BrowserConfig};

fn escape_html(s: &str) -> String {
    s.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&#39;")
}

pub fn render_newtab_html(cfg: &BrowserConfig, bookmarks: &[Bookmark]) -> String {
    let fg = if cfg.dark_mode { "#F5F9FF" } else { "#1F2937" };
    let fg_dim = if cfg.dark_mode {
        "rgba(230,238,250,0.72)"
    } else {
        "rgba(30,41,59,0.68)"
    };
    let search_bg = if cfg.dark_mode {
        "rgba(255,255,255,0.14)"
    } else {
        "rgba(255,255,255,0.88)"
    };
    let search_hover = if cfg.dark_mode {
        "rgba(255,255,255,0.20)"
    } else {
        "rgba(255,255,255,0.96)"
    };
    let icon_bg = if cfg.dark_mode {
        "rgba(255,255,255,0.12)"
    } else {
        "rgba(255,255,255,0.72)"
    };
    let border = format!(
        "rgba(255,255,255,{:.2})",
        cfg.specular_intensity.clamp(0.14, 0.72)
    );
    let accent = escape_html(&cfg.accent_color);
    let search_tpl = escape_html(cfg.search_url_template());

    let mut tiles = String::new();
    for bm in bookmarks {
        let label = escape_html(&bm.title);
        let href = escape_html(&bm.url);
        let icon = if bm.icon.trim().is_empty() {
            bm.title.chars().take(2).collect::<String>().to_uppercase()
        } else {
            escape_html(&bm.icon)
        };
        tiles.push_str(&format!(
            r#"<a class="shortcut" href="{href}">
                <div class="circle">{icon}</div>
                <div class="label">{label}</div>
            </a>"#
        ));
    }

    format!(
        r#"<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>New Tab</title>
<style>
* {{ box-sizing: border-box; margin: 0; padding: 0; }}
html, body {{
    height: 100%;
    background: transparent !important;
    color: {fg};
    font-family: "Inter", "SF Pro Display", "Adwaita Sans", system-ui, sans-serif;
    overflow: hidden;
    user-select: none;
}}
body {{
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    padding-bottom: 8vh;
    gap: 26px;
}}
.wordmark {{
    font-size: 72px;
    font-weight: 500;
    letter-spacing: -2px;
    line-height: 1;
    color: {fg};
    text-shadow: 0 4px 24px rgba(0,0,0,0.28);
}}
.search-shell {{
    width: min(560px, 88vw);
    height: 46px;
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 0 20px;
    border-radius: 999px;
    background: {search_bg};
    border: 1px solid {border};
    box-shadow: 0 8px 28px rgba(0,0,0,0.22);
    transition: background 150ms ease, border-color 150ms ease, box-shadow 150ms ease;
}}
.search-shell:focus-within {{
    background: {search_hover};
    border-color: {accent};
    box-shadow: 0 0 0 2px color-mix(in srgb, {accent} 28%, transparent), 0 10px 32px rgba(0,0,0,0.26);
}}
.search-shell input {{
    flex: 1;
    border: none;
    outline: none;
    background: transparent;
    color: {fg};
    font-size: 15px;
    font-family: inherit;
}}
.search-shell input::placeholder {{
    color: {fg_dim};
}}
.shortcuts {{
    display: flex;
    flex-wrap: wrap;
    justify-content: center;
    gap: 10px;
    max-width: 660px;
    margin-top: 2px;
}}
.shortcut {{
    width: 96px;
    padding: 10px 6px;
    border-radius: 12px;
    text-decoration: none;
    color: {fg};
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 10px;
    transition: background 140ms ease;
}}
.shortcut:hover {{
    background: rgba(255,255,255,0.10);
}}
.circle {{
    width: 48px;
    height: 48px;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 600;
    font-size: 14px;
    color: {fg};
    background: {icon_bg};
    border: 1px solid {border};
    box-shadow: 0 4px 14px rgba(0,0,0,0.16);
}}
.label {{
    font-size: 12px;
    font-weight: 400;
    color: {fg};
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
    max-width: 84px;
    text-align: center;
}}
</style>
</head>
<body>
    <div class="wordmark">Quasar</div>
    <form class="search-shell" id="sf">
        <span style="opacity:0.65;font-size:16px;">&#x2315;</span>
        <input id="q" type="text" placeholder="Search Google or type a URL" autofocus autocomplete="off">
    </form>
    <div class="shortcuts">{tiles}</div>
<script>
const tpl = "{search_tpl}";
document.getElementById('sf').addEventListener('submit', function(e) {{
    e.preventDefault();
    const v = document.getElementById('q').value.trim();
    if (!v) return;
    if (/^https?:\/\//i.test(v)) {{
        window.location.href = v;
    }} else if (!v.includes(' ') && (v.includes('.') || v.startsWith('localhost'))) {{
        window.location.href = (v.startsWith('localhost') ? 'http://' : 'https://') + v;
    }} else {{
        window.location.href = tpl.replace('%s', encodeURIComponent(v));
    }}
}});
</script>
</body>
</html>"#
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::config::default_bookmarks;

    #[test]
    fn test_newtab_html_transparent_and_has_bookmarks() {
        let cfg = BrowserConfig::default();
        let html = render_newtab_html(&cfg, &default_bookmarks());
        assert!(html.contains("background: transparent !important;"));
        assert!(html.contains("GitHub"));
        assert!(html.contains("https://github.com"));
        assert!(html.contains("Search Google or type a URL"));
    }
}
