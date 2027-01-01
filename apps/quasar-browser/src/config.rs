use serde::{Deserialize, Serialize};
use std::fs;
use std::path::{Path, PathBuf};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct BrowserConfig {
    pub preset: String,
    pub layout: String, // "sidebar" | "topbar"
    pub glass_opacity: f64,
    pub corner_radius: u32,
    pub specular_intensity: f64,
    pub sidebar_width: i32,
    pub accent_color: String,
    pub tint_color: String,
    pub dark_mode: bool,
    pub default_zoom: f64,
    pub search_engine: String, // "google" | "duckduckgo" | "startpage" | "kagi" | "youtube" | "custom"
    pub custom_search_url: String,
    pub adblock_enabled: bool,
    pub userscripts_enabled: bool,
    pub easylist_url: String,
    pub force_dark_web: bool,
    pub auto_suspend_minutes: u32,
    pub restore_session: bool,
    pub block_popups: bool,
    pub smooth_scrolling: bool,
    pub hardware_accel: bool,
    pub homepage: String,
    #[serde(default = "default_workspaces")]
    pub workspaces: Vec<Workspace>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Workspace {
    pub id: String,
    pub name: String,
    pub color: String,
}

pub fn default_workspaces() -> Vec<Workspace> {
    vec![
        Workspace {
            id: "main".to_string(),
            name: "Main".to_string(),
            color: "#64D2FF".to_string(),
        },
        Workspace {
            id: "work".to_string(),
            name: "Work".to_string(),
            color: "#BF5AF2".to_string(),
        },
        Workspace {
            id: "chill".to_string(),
            name: "Chill".to_string(),
            color: "#30D158".to_string(),
        },
    ]
}

impl Default for BrowserConfig {
    fn default() -> Self {
        Self {
            preset: "liquid-glass-dark".to_string(),
            layout: "topbar".to_string(),
            glass_opacity: 0.38,
            corner_radius: 18,
            specular_intensity: 0.34,
            sidebar_width: 236,
            accent_color: "#64D2FF".to_string(),
            tint_color: "#0E1522".to_string(),
            dark_mode: true,
            default_zoom: 1.0,
            search_engine: "google".to_string(),
            custom_search_url: "https://www.google.com/search?q=%s".to_string(),
            adblock_enabled: true,
            userscripts_enabled: true,
            easylist_url: "https://easylist.to/easylist/easylist.txt".to_string(),
            force_dark_web: false,
            auto_suspend_minutes: 10,
            restore_session: true,
            block_popups: true,
            smooth_scrolling: true,
            hardware_accel: true,
            homepage: "quasar://newtab".to_string(),
            workspaces: default_workspaces(),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Bookmark {
    pub title: String,
    pub url: String,
    #[serde(default)]
    pub icon: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct HistoryItem {
    pub title: String,
    pub url: String,
    pub visited_at: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SessionTab {
    pub url: String,
    #[serde(default = "default_workspace_id")]
    pub workspace_id: String,
}

fn default_workspace_id() -> String {
    "main".to_string()
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct SessionState {
    #[serde(default)]
    pub urls: Vec<String>,
    #[serde(default)]
    pub tabs: Vec<SessionTab>,
    #[serde(default = "default_workspace_id")]
    pub active_workspace: String,
    #[serde(default)]
    pub active_index: usize,
}

pub fn config_dir() -> PathBuf {
    let base = std::env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .or_else(|| std::env::var_os("HOME").map(|h| PathBuf::from(h).join(".config")))
        .unwrap_or_else(|| PathBuf::from("."));
    base.join("quasar-browser")
}

pub fn data_dir() -> PathBuf {
    let base = std::env::var_os("XDG_DATA_HOME")
        .map(PathBuf::from)
        .or_else(|| std::env::var_os("HOME").map(|h| PathBuf::from(h).join(".local/share")))
        .unwrap_or_else(|| PathBuf::from("."));
    base.join("quasar-browser")
}

pub fn config_path() -> PathBuf {
    config_dir().join("config.json")
}

pub fn bookmarks_path() -> PathBuf {
    config_dir().join("bookmarks.json")
}

pub fn history_path() -> PathBuf {
    config_dir().join("history.json")
}

pub fn session_path() -> PathBuf {
    config_dir().join("session.json")
}

pub fn user_css_path() -> PathBuf {
    config_dir().join("user.css")
}

pub fn web_user_css_path() -> PathBuf {
    config_dir().join("web-user.css")
}

pub fn adblock_custom_path() -> PathBuf {
    config_dir().join("adblock-custom.json")
}

pub fn easylist_path() -> PathBuf {
    config_dir().join("easylist.txt")
}

pub fn userscripts_dir() -> PathBuf {
    config_dir().join("userscripts")
}

pub fn write_atomic(path: &Path, data: &str) -> std::io::Result<()> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    let tmp = path.with_extension("tmp");
    fs::write(&tmp, data)?;
    fs::rename(&tmp, path)?;
    Ok(())
}

impl BrowserConfig {
    pub fn load() -> Self {
        let p = config_path();
        if let Ok(raw) = fs::read_to_string(&p) {
            if let Ok(cfg) = serde_json::from_str::<BrowserConfig>(&raw) {
                return cfg;
            }
        }
        let cfg = Self::default();
        let _ = cfg.save();
        cfg
    }

    pub fn save(&self) -> std::io::Result<()> {
        let json = serde_json::to_string_pretty(self)
            .map_err(|e| std::io::Error::new(std::io::ErrorKind::InvalidData, e))?;
        write_atomic(&config_path(), &json)
    }

    pub fn apply_preset(&mut self, name: &str) {
        self.preset = name.to_string();
        match name {
            "liquid-glass-dark" => {
                self.dark_mode = true;
                self.tint_color = "#0E1522".to_string();
                self.accent_color = "#64D2FF".to_string();
                self.glass_opacity = 0.38;
                self.specular_intensity = 0.34;
                self.corner_radius = 18;
            }
            "liquid-glass-light" => {
                self.dark_mode = false;
                self.tint_color = "#F2F7FF".to_string();
                self.accent_color = "#0071E3".to_string();
                self.glass_opacity = 0.54;
                self.specular_intensity = 0.80;
                self.corner_radius = 18;
            }
            "crystal-clear" => {
                self.dark_mode = true;
                self.tint_color = "#0A101C".to_string();
                self.accent_color = "#A9E4FF".to_string();
                self.glass_opacity = 0.20;
                self.specular_intensity = 0.45;
                self.corner_radius = 22;
            }
            "midnight" => {
                self.dark_mode = true;
                self.tint_color = "#07090F".to_string();
                self.accent_color = "#7C9CFF".to_string();
                self.glass_opacity = 0.72;
                self.specular_intensity = 0.22;
                self.corner_radius = 14;
            }
            "quasar-sync" => {
                self.sync_from_quasar_desktop();
            }
            _ => {}
        }
    }

    pub fn sync_from_quasar_desktop(&mut self) {
        let Some(home) = std::env::var_os("HOME") else {
            return;
        };
        let p = PathBuf::from(home).join(".config/quasar/settings.json");
        let Ok(raw) = fs::read_to_string(p) else {
            return;
        };
        let Ok(v) = serde_json::from_str::<serde_json::Value>(&raw) else {
            return;
        };
        if let Some(app) = v.get("appearance") {
            if let Some(accent) = app.get("accentColor").and_then(|x| x.as_str()) {
                if accent.starts_with('#') && accent.len() == 7 {
                    self.accent_color = accent.to_string();
                }
            }
            if let Some(scheme) = app.get("colorScheme").and_then(|x| x.as_str()) {
                self.dark_mode = scheme != "light";
                self.tint_color = if self.dark_mode {
                    "#0E1522".to_string()
                } else {
                    "#F2F7FF".to_string()
                };
            }
            if let Some(r) = app.get("cornerRadius").and_then(|x| x.as_u64()) {
                self.corner_radius = r.clamp(6, 26) as u32;
            }
        }
        self.preset = "quasar-sync".to_string();
    }

    pub fn search_url_template(&self) -> &str {
        match self.search_engine.as_str() {
            "duckduckgo" => "https://duckduckgo.com/?q=%s",
            "startpage" => "https://www.startpage.com/do/search?q=%s",
            "kagi" => "https://kagi.com/search?q=%s",
            "youtube" => "https://www.youtube.com/results?search_query=%s",
            "custom" if self.custom_search_url.contains("%s") => &self.custom_search_url,
            _ => "https://www.google.com/search?q=%s",
        }
    }
}

pub fn default_bookmarks() -> Vec<Bookmark> {
    vec![
        Bookmark {
            title: "GitHub".into(),
            url: "https://github.com".into(),
            icon: "GH".into(),
        },
        Bookmark {
            title: "YouTube".into(),
            url: "https://www.youtube.com".into(),
            icon: "YT".into(),
        },
        Bookmark {
            title: "Arch Wiki".into(),
            url: "https://wiki.archlinux.org".into(),
            icon: "AW".into(),
        },
        Bookmark {
            title: "Wikipedia".into(),
            url: "https://en.wikipedia.org".into(),
            icon: "WK".into(),
        },
        Bookmark {
            title: "Google".into(),
            url: "https://www.google.com".into(),
            icon: "GG".into(),
        },
    ]
}

pub fn load_bookmarks() -> Vec<Bookmark> {
    if let Ok(raw) = fs::read_to_string(bookmarks_path()) {
        if let Ok(list) = serde_json::from_str::<Vec<Bookmark>>(&raw) {
            return list;
        }
    }
    let list = default_bookmarks();
    let _ = save_bookmarks(&list);
    list
}

pub fn save_bookmarks(list: &[Bookmark]) -> std::io::Result<()> {
    let json = serde_json::to_string_pretty(list)
        .map_err(|e| std::io::Error::new(std::io::ErrorKind::InvalidData, e))?;
    write_atomic(&bookmarks_path(), &json)
}

pub fn load_history() -> Vec<HistoryItem> {
    if let Ok(raw) = fs::read_to_string(history_path()) {
        if let Ok(list) = serde_json::from_str::<Vec<HistoryItem>>(&raw) {
            return list;
        }
    }
    Vec::new()
}

pub fn save_history(list: &[HistoryItem]) -> std::io::Result<()> {
    let capped: Vec<&HistoryItem> = list.iter().rev().take(250).rev().collect();
    let json = serde_json::to_string_pretty(&capped)
        .map_err(|e| std::io::Error::new(std::io::ErrorKind::InvalidData, e))?;
    write_atomic(&history_path(), &json)
}

pub fn load_session() -> SessionState {
    if let Ok(raw) = fs::read_to_string(session_path()) {
        if let Ok(s) = serde_json::from_str::<SessionState>(&raw) {
            return s;
        }
    }
    SessionState::default()
}

pub fn save_session(state: &SessionState) -> std::io::Result<()> {
    let json = serde_json::to_string_pretty(state)
        .map_err(|e| std::io::Error::new(std::io::ErrorKind::InvalidData, e))?;
    write_atomic(&session_path(), &json)
}

pub fn resolve_input_to_url(input: &str, cfg: &BrowserConfig) -> String {
    let trimmed = input.trim();
    if trimmed.is_empty() || trimmed == "quasar://newtab" {
        return "quasar://newtab".to_string();
    }
    if trimmed.starts_with("http://")
        || trimmed.starts_with("https://")
        || trimmed.starts_with("file://")
        || trimmed.starts_with("about:")
    {
        return trimmed.to_string();
    }
    // Check if it looks like localhost or a bare domain/IP with optional port/path
    let has_space = trimmed.contains(' ');
    if !has_space {
        let host_part = trimmed.split('/').next().unwrap_or(trimmed);
        if host_part.starts_with("localhost")
            || host_part.starts_with("127.0.0.1")
            || host_part.starts_with("[::1]")
        {
            return format!("http://{trimmed}");
        }
        if host_part.contains('.') && url::Url::parse(&format!("https://{trimmed}")).is_ok() {
            return format!("https://{trimmed}");
        }
    }
    let encoded: String = url::form_urlencoded::byte_serialize(trimmed.as_bytes()).collect();
    cfg.search_url_template().replace("%s", &encoded)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_resolve_urls_and_queries() {
        let cfg = BrowserConfig::default();
        assert_eq!(resolve_input_to_url("", &cfg), "quasar://newtab");
        assert_eq!(resolve_input_to_url("quasar://newtab", &cfg), "quasar://newtab");
        assert_eq!(
            resolve_input_to_url("https://example.com", &cfg),
            "https://example.com"
        );
        assert_eq!(
            resolve_input_to_url("github.com", &cfg),
            "https://github.com"
        );
        assert_eq!(
            resolve_input_to_url("localhost:3000/api", &cfg),
            "http://localhost:3000/api"
        );
        assert_eq!(
            resolve_input_to_url("rust browser", &cfg),
            "https://www.google.com/search?q=rust+browser"
        );
    }

    #[test]
    fn test_config_roundtrip_and_presets() {
        let mut cfg = BrowserConfig::default();
        cfg.apply_preset("crystal-clear");
        assert_eq!(cfg.glass_opacity, 0.20);
        let raw = serde_json::to_string(&cfg).unwrap();
        let parsed: BrowserConfig = serde_json::from_str(&raw).unwrap();
        assert_eq!(parsed.preset, "crystal-clear");
        assert_eq!(parsed.corner_radius, 22);
    }
}
