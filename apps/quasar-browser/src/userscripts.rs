use crate::config::userscripts_dir;
use std::fs;
use webkit6::{UserContentInjectedFrames, UserContentManager, UserScript, UserScriptInjectionTime};

#[derive(Debug, Clone)]
pub struct ParsedUserScript {
    pub name: String,
    pub source: String,
    pub allow_list: Vec<String>,
    pub block_list: Vec<String>,
    pub injection_time: UserScriptInjectionTime,
    pub frames: UserContentInjectedFrames,
}

pub fn parse_userscript_source(filename: &str, source: &str) -> ParsedUserScript {
    let mut name = filename.to_string();
    let mut allow_list: Vec<String> = Vec::new();
    let mut block_list: Vec<String> = Vec::new();
    let mut run_at_start = false;
    let mut no_frames = false;

    let mut in_meta = false;
    for line in source.lines() {
        let t = line.trim();
        if t.contains("==UserScript==") {
            in_meta = true;
            continue;
        }
        if t.contains("==/UserScript==") {
            break;
        }
        if !in_meta {
            continue;
        }
        let body = t
            .strip_prefix("//")
            .map(str::trim)
            .unwrap_or(t);
        if let Some(rest) = body.strip_prefix("@name") {
            let v = rest.trim();
            if !v.is_empty() {
                name = v.to_string();
            }
        } else if let Some(rest) = body.strip_prefix("@match") {
            let v = rest.trim();
            if !v.is_empty() {
                allow_list.push(normalize_match_pattern(v));
            }
        } else if let Some(rest) = body.strip_prefix("@include") {
            let v = rest.trim();
            if !v.is_empty() && !v.starts_with('/') {
                allow_list.push(normalize_match_pattern(v));
            }
        } else if let Some(rest) = body.strip_prefix("@exclude") {
            let v = rest.trim();
            if !v.is_empty() && !v.starts_with('/') {
                block_list.push(normalize_match_pattern(v));
            }
        } else if let Some(rest) = body.strip_prefix("@run-at") {
            if rest.trim() == "document-start" {
                run_at_start = true;
            }
        } else if body.starts_with("@noframes") {
            no_frames = true;
        }
    }

    ParsedUserScript {
        name,
        source: source.to_string(),
        allow_list,
        block_list,
        injection_time: if run_at_start {
            UserScriptInjectionTime::Start
        } else {
            UserScriptInjectionTime::End
        },
        frames: if no_frames {
            UserContentInjectedFrames::TopFrame
        } else {
            UserContentInjectedFrames::AllFrames
        },
    }
}

fn normalize_match_pattern(raw: &str) -> String {
    if raw == "*" {
        return "*://*/*".to_string();
    }
    if let Some(rest) = raw.strip_prefix("*://") {
        if rest.contains('/') {
            return raw.to_string();
        }
        return format!("{raw}/*");
    }
    raw.to_string()
}

pub fn load_userscripts() -> Vec<ParsedUserScript> {
    let dir = userscripts_dir();
    let _ = fs::create_dir_all(&dir);
    let Ok(entries) = fs::read_dir(&dir) else {
        return Vec::new();
    };
    let mut paths: Vec<_> = entries
        .flatten()
        .map(|e| e.path())
        .filter(|p| {
            p.is_file()
                && p.file_name()
                    .and_then(|n| n.to_str())
                    .map(|s| s.ends_with(".user.js") || s.ends_with(".js"))
                    .unwrap_or(false)
        })
        .collect();
    paths.sort();

    let mut out = Vec::new();
    for p in paths {
        let Ok(src) = fs::read_to_string(&p) else {
            continue;
        };
        if src.trim().is_empty() {
            continue;
        }
        let fname = p
            .file_name()
            .and_then(|n| n.to_str())
            .unwrap_or("script.user.js");
        out.push(parse_userscript_source(fname, &src));
    }
    out
}

pub fn apply_userscripts(ucm: &UserContentManager, scripts: &[ParsedUserScript], enabled: bool) {
    ucm.remove_all_scripts();
    if !enabled {
        return;
    }
    for s in scripts {
        let allow_refs: Vec<&str> = s.allow_list.iter().map(|x| x.as_str()).collect();
        let block_refs: Vec<&str> = s.block_list.iter().map(|x| x.as_str()).collect();
        let us = UserScript::new(
            &s.source,
            s.frames,
            s.injection_time,
            &allow_refs,
            &block_refs,
        );
        ucm.add_script(&us);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_userscript_metadata() {
        let sample = r#"
// ==UserScript==
// @name        Clean YouTube
// @match       https://*.youtube.com/*
// @exclude     https://music.youtube.com/*
// @run-at      document-start
// @noframes
// ==/UserScript==
console.log("hi");
"#;
        let parsed = parse_userscript_source("yt.user.js", sample);
        assert_eq!(parsed.name, "Clean YouTube");
        assert_eq!(parsed.allow_list, vec!["https://*.youtube.com/*"]);
        assert_eq!(parsed.block_list, vec!["https://music.youtube.com/*"]);
        assert_eq!(parsed.injection_time, UserScriptInjectionTime::Start);
        assert_eq!(parsed.frames, UserContentInjectedFrames::TopFrame);
    }

    #[test]
    fn test_normalize_match() {
        assert_eq!(normalize_match_pattern("*"), "*://*/*");
        assert_eq!(normalize_match_pattern("*://example.com"), "*://example.com/*");
        assert_eq!(
            normalize_match_pattern("https://github.com/*"),
            "https://github.com/*"
        );
    }
}
