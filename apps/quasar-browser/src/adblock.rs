use crate::config::{adblock_custom_path, easylist_path};
use serde_json::{json, Value};
use std::fs;
use std::path::Path;

const MAX_EASYLIST_URL_RULES: usize = 12_000;
const MAX_GLOBAL_COSMETIC_SELECTORS: usize = 6_000;
const COSMETIC_BATCH_SIZE: usize = 200;

pub const BUILTIN_ADBLOCK_JSON: &str = r#"[
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*doubleclick\\.net/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*googlesyndication\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*googleadservices\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*google-analytics\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*googletagmanager\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://adservice\\.google\\." }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*taboola\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*outbrain\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*mc\\.yandex\\.ru/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*an\\.yandex\\.ru/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*hotjar\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*scorecardresearch\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*criteo\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*adnxs\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://connect\\.facebook\\.net/.*/fbevents\\.js" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*amazon-adsystem\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*popads\\.net/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*zedo\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*quantserve\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": "^https?://([a-z0-9-]+\\.)*mgid\\.com/" }, "action": { "type": "block" } },
  { "trigger": { "url-filter": ".*" }, "action": { "type": "css-display-none", "selector": "ins.adsbygoogle, [id^='google_ads_'], .ad-banner, .adsbygoogle" } }
]"#;

fn escape_regex_literal(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 8);
    for ch in s.chars() {
        match ch {
            '.' | '+' | '?' | '(' | ')' | '[' | ']' | '{' | '}' | '^' | '$' | '|' | '\\' => {
                out.push('\\');
                out.push(ch);
            }
            '*' => out.push_str(".*"),
            _ => out.push(ch),
        }
    }
    out
}

fn is_safe_domain(d: &str) -> bool {
    !d.is_empty()
        && d.contains('.')
        && d.len() <= 253
        && d.bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'.' || b == b'-')
}

pub fn parse_easylist_to_rules(raw: &str) -> (Vec<Value>, usize) {
    let mut url_rules: Vec<Value> = Vec::new();
    let mut global_cosmetics: Vec<String> = Vec::new();

    for line in raw.lines() {
        let s = line.trim();
        if s.is_empty()
            || s.starts_with('!')
            || s.starts_with('[')
            || s.starts_with("@@")
            || s.contains("#?#")
            || s.contains("#$#")
            || s.contains("#@#")
        {
            continue;
        }

        // Cosmetic hiding rule: ##selector or domain##selector
        if let Some(pos) = s.find("##") {
            let domains_part = &s[..pos];
            let selector = s[pos + 2..].trim();
            if selector.is_empty() || selector.contains('\n') || selector.len() > 240 {
                continue;
            }
            if domains_part.is_empty() {
                if global_cosmetics.len() < MAX_GLOBAL_COSMETIC_SELECTORS {
                    global_cosmetics.push(selector.to_string());
                }
            } else if url_rules.len() < MAX_EASYLIST_URL_RULES {
                let if_domains: Vec<String> = domains_part
                    .split(',')
                    .map(|d| d.trim())
                    .filter(|d| !d.starts_with('~') && is_safe_domain(d))
                    .map(|d| format!("*{d}"))
                    .collect();
                if !if_domains.is_empty() {
                    url_rules.push(json!({
                        "trigger": {
                            "url-filter": ".*",
                            "if-domain": if_domains
                        },
                        "action": {
                            "type": "css-display-none",
                            "selector": selector
                        }
                    }));
                }
            }
            continue;
        }

        if url_rules.len() >= MAX_EASYLIST_URL_RULES {
            continue;
        }

        // Split ABP options ($third-party, etc.)
        let (pattern, opts) = match s.split_once('$') {
            Some((p, o)) => (p.trim(), o.trim()),
            None => (s, ""),
        };
        if pattern.is_empty() || pattern.starts_with('/') && pattern.ends_with('/') {
            continue; // skip raw regex rules for WebKit compatibility
        }

        let third_party_only = opts
            .split(',')
            .any(|o| o.trim() == "third-party" || o.trim() == "3p");

        let url_filter = if let Some(rest) = pattern.strip_prefix("||") {
            let host_end = rest
                .find(|c: char| c == '^' || c == '/')
                .unwrap_or(rest.len());
            let host = &rest[..host_end];
            if !is_safe_domain(host) {
                continue;
            }
            let escaped_host = escape_regex_literal(host);
            let tail = &rest[host_end..];
            if tail.is_empty() || tail == "^" {
                format!("^https?://([a-z0-9-]+\\.)*{escaped_host}([:/]|$)")
            } else {
                let tail_clean = tail.replace('^', "([/?&=#]|$)");
                let escaped_tail = escape_regex_literal(&tail_clean)
                    .replace("\\(\\[/\\?&=#\\]\\|\\$\\)", "([/?&=#]|$)");
                format!("^https?://([a-z0-9-]+\\.)*{escaped_host}{escaped_tail}")
            }
        } else {
            // Simple substring rule
            if pattern.len() < 8 || !pattern.is_ascii() {
                continue;
            }
            let escaped = escape_regex_literal(&pattern.replace('^', ""));
            escaped
        };

        let mut trigger = json!({ "url-filter": url_filter });
        if third_party_only {
            trigger["load-type"] = json!(["third-party"]);
        }
        url_rules.push(json!({
            "trigger": trigger,
            "action": { "type": "block" }
        }));
    }

    let cosmetic_count = global_cosmetics.len();
    for chunk in global_cosmetics.chunks(COSMETIC_BATCH_SIZE) {
        url_rules.push(json!({
            "trigger": { "url-filter": ".*" },
            "action": {
                "type": "css-display-none",
                "selector": chunk.join(", ")
            }
        }));
    }

    let logical_total = url_rules.len().saturating_sub(
        if cosmetic_count == 0 {
            0
        } else {
            cosmetic_count.div_ceil(COSMETIC_BATCH_SIZE)
        },
    ) + cosmetic_count;

    (url_rules, logical_total)
}

pub fn easylist_stats() -> (bool, usize) {
    let p = easylist_path();
    let Ok(raw) = fs::read_to_string(&p) else {
        return (false, 0);
    };
    let (_, count) = parse_easylist_to_rules(&raw);
    (true, count)
}

pub fn download_easylist(url: &str) -> Result<usize, String> {
    let p = easylist_path();
    if let Some(parent) = p.parent() {
        fs::create_dir_all(parent).map_err(|e| e.to_string())?;
    }
    let tmp = p.with_extension("tmp");
    let status = std::process::Command::new("curl")
        .args(["-fsSL", "--max-time", "25", "-o"])
        .arg(&tmp)
        .arg(url)
        .status()
        .map_err(|e| format!("curl failed: {e}"))?;
    if !status.success() {
        let _ = fs::remove_file(&tmp);
        return Err(format!("Download failed (exit {})", status.code().unwrap_or(-1)));
    }
    let raw = fs::read_to_string(&tmp).map_err(|e| e.to_string())?;
    let (_, count) = parse_easylist_to_rules(&raw);
    if count == 0 {
        let _ = fs::remove_file(&tmp);
        return Err("No valid EasyList rules found".to_string());
    }
    fs::rename(&tmp, &p).map_err(|e| e.to_string())?;
    Ok(count)
}

pub fn import_easylist_file(src: &Path) -> Result<usize, String> {
    let raw = fs::read_to_string(src).map_err(|e| e.to_string())?;
    let (_, count) = parse_easylist_to_rules(&raw);
    if count == 0 {
        return Err("No valid EasyList rules found in file".to_string());
    }
    let dest = easylist_path();
    if let Some(parent) = dest.parent() {
        fs::create_dir_all(parent).map_err(|e| e.to_string())?;
    }
    fs::write(&dest, raw).map_err(|e| e.to_string())?;
    Ok(count)
}

pub fn merged_rules_json() -> String {
    let mut base: Vec<Value> = serde_json::from_str(BUILTIN_ADBLOCK_JSON).unwrap_or_default();
    if let Ok(raw) = fs::read_to_string(easylist_path()) {
        let (extra, _) = parse_easylist_to_rules(&raw);
        base.extend(extra);
    }
    if let Ok(raw) = fs::read_to_string(adblock_custom_path()) {
        if let Ok(Value::Array(extra)) = serde_json::from_str::<Value>(&raw) {
            base.extend(extra);
        }
    }
    serde_json::to_string(&base).unwrap_or_else(|_| BUILTIN_ADBLOCK_JSON.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_adblock_json_valid() {
        let v: Value = serde_json::from_str(BUILTIN_ADBLOCK_JSON).unwrap();
        let arr = v.as_array().unwrap();
        assert!(arr.len() >= 20);
        for item in arr {
            assert!(item.get("trigger").is_some());
            assert!(item.get("action").is_some());
        }
    }

    #[test]
    fn test_parse_easylist_rules() {
        let sample = r#"
[Adblock Plus 2.0]
! Comment line
||ads.example.com^
||tracker.test.org^$third-party
@@||allow.example.com^
##.sponsored-box
news.example.com##.top-ad
"#;
        let (rules, count) = parse_easylist_to_rules(sample);
        assert_eq!(count, 4);
        assert_eq!(rules.len(), 4);
        let serialized = serde_json::to_string(&rules).unwrap();
        assert!(serialized.contains("ads\\\\.example\\\\.com"));
        assert!(serialized.contains("third-party"));
        assert!(serialized.contains(".sponsored-box"));
        assert!(serialized.contains("*news.example.com"));
    }
}
