use crate::config::BrowserConfig;
use crate::newtab::render_newtab_html;
use crate::theme::{force_dark_web_css, load_web_user_css};
use crate::userscripts::{apply_userscripts, ParsedUserScript};
use gtk4::gdk;
use gtk4::prelude::*;
use gtk4::{Align, Box as GtkBox, Button, Label, Orientation};
use std::time::Instant;
use webkit6::prelude::*;
use webkit6::{
    HardwareAccelerationPolicy, NavigationPolicyDecision, NetworkSession, PolicyDecisionType,
    Settings as WebSettings, UserContentFilter, UserContentManager, UserContentInjectedFrames,
    UserStyleLevel, UserStyleSheet, WebView,
};

pub struct TabEntry {
    pub id: u64,
    pub workspace_id: String,
    pub url: String,
    pub title: String,
    pub is_private: bool,
    pub is_suspended: bool,
    pub is_playing_audio: bool,
    pub last_active: Instant,
    pub container: GtkBox,
    pub webview: Option<WebView>,
    pub sidebar_row: GtkBox,
    pub sidebar_title: Label,
    pub sidebar_badge: Label,
    pub topbar_chip: GtkBox,
    pub topbar_title: Label,
}

pub fn apply_web_settings(webview: &WebView, cfg: &BrowserConfig) {
    let settings = WebSettings::new();
    settings.set_enable_smooth_scrolling(cfg.smooth_scrolling);
    settings.set_enable_developer_extras(true);
    settings.set_enable_dns_prefetching(true);
    settings.set_enable_page_cache(true);
    settings.set_javascript_can_open_windows_automatically(!cfg.block_popups);
    settings.set_hardware_acceleration_policy(if cfg.hardware_accel {
        HardwareAccelerationPolicy::Always
    } else {
        HardwareAccelerationPolicy::Never
    });
    settings.set_enable_webgl(true);
    settings.set_enable_media(true);
    settings.set_enable_webaudio(true);
    webview.set_settings(&settings);
    webview.set_zoom_level(cfg.default_zoom.clamp(0.7, 1.5));
}

pub fn apply_user_styles(ucm: &UserContentManager, cfg: &BrowserConfig) {
    ucm.remove_all_style_sheets();
    if cfg.force_dark_web {
        let sheet = UserStyleSheet::new(
            force_dark_web_css(),
            UserContentInjectedFrames::AllFrames,
            UserStyleLevel::User,
            &[],
            &[],
        );
        ucm.add_style_sheet(&sheet);
    }
    if let Some(custom) = load_web_user_css() {
        let sheet = UserStyleSheet::new(
            &custom,
            UserContentInjectedFrames::AllFrames,
            UserStyleLevel::User,
            &[],
            &[],
        );
        ucm.add_style_sheet(&sheet);
    }
}

pub fn update_webview_transparency(webview: &WebView, url: &str) {
    if url.is_empty() || url == "quasar://newtab" || url == "about:blank" {
        webview.set_background_color(&gdk::RGBA::new(0.0, 0.0, 0.0, 0.0));
    } else {
        webview.set_background_color(&gdk::RGBA::new(1.0, 1.0, 1.0, 1.0));
    }
}

pub fn build_webview<FNewTab, FState>(
    tab_id: u64,
    initial_url: &str,
    session: &NetworkSession,
    cfg: &BrowserConfig,
    adblock_filter: Option<&UserContentFilter>,
    userscripts: &[ParsedUserScript],
    bookmarks: &[crate::config::Bookmark],
    on_new_tab: FNewTab,
    on_state_change: FState,
) -> WebView
where
    FNewTab: Fn(String) + 'static,
    FState: Fn(u64, Option<String>, Option<String>, Option<f64>, Option<bool>) + 'static,
{
    let ucm = UserContentManager::new();
    if cfg.adblock_enabled {
        if let Some(f) = adblock_filter {
            ucm.add_filter(f);
        }
    }
    apply_user_styles(&ucm, cfg);
    apply_userscripts(&ucm, userscripts, cfg.userscripts_enabled);

    let webview = WebView::builder()
        .network_session(session)
        .user_content_manager(&ucm)
        .build();
    webview.set_hexpand(true);
    webview.set_vexpand(true);
    apply_web_settings(&webview, cfg);
    update_webview_transparency(&webview, initial_url);

    let on_state = std::rc::Rc::new(on_state_change);

    {
        let on_state = on_state.clone();
        webview.connect_uri_notify(move |wv| {
            let uri = wv.uri().map(|u| u.to_string()).unwrap_or_default();
            update_webview_transparency(wv, &uri);
            on_state(tab_id, Some(uri), None, None, None);
        });
    }
    {
        let on_state = on_state.clone();
        webview.connect_title_notify(move |wv| {
            let title = wv.title().map(|t| t.to_string()).unwrap_or_default();
            on_state(tab_id, None, Some(title), None, None);
        });
    }
    {
        let on_state = on_state.clone();
        webview.connect_estimated_load_progress_notify(move |wv| {
            on_state(tab_id, None, None, Some(wv.estimated_load_progress()), None);
        });
    }
    {
        let on_state = on_state.clone();
        webview.connect_is_playing_audio_notify(move |wv| {
            on_state(tab_id, None, None, None, Some(wv.is_playing_audio()));
        });
    }

    webview.connect_decide_policy(move |_wv, decision, dtype| {
        if dtype == PolicyDecisionType::NewWindowAction {
            if let Some(nav) = decision.downcast_ref::<NavigationPolicyDecision>() {
                if let Some(action) = nav.navigation_action() {
                    if let Some(req) = action.request() {
                        if let Some(uri) = req.uri() {
                            on_new_tab(uri.to_string());
                            decision.ignore();
                            return true;
                        }
                    }
                }
            }
        }
        false
    });

    if initial_url.is_empty() || initial_url == "quasar://newtab" {
        let html = render_newtab_html(cfg, bookmarks);
        webview.load_html(&html, None);
    } else {
        webview.load_uri(initial_url);
    }

    webview
}

pub fn clear_box_children(b: &GtkBox) {
    while let Some(child) = b.first_child() {
        b.remove(&child);
    }
}

pub fn build_suspended_card<FWake>(url: &str, title: &str, on_wake: FWake) -> GtkBox
where
    FWake: Fn() + 'static,
{
    let outer = GtkBox::new(Orientation::Vertical, 12);
    outer.set_halign(Align::Center);
    outer.set_valign(Align::Center);
    outer.set_hexpand(true);
    outer.set_vexpand(true);

    let card = GtkBox::new(Orientation::Vertical, 10);
    card.add_css_class("glass-card");
    card.set_halign(Align::Center);
    card.set_width_request(340);

    let icon = Label::new(Some("Tab Hibernated (0 MB)"));
    icon.add_css_class("section-label");

    let title_lbl = Label::new(Some(if title.is_empty() { "Suspended Tab" } else { title }));
    title_lbl.set_ellipsize(gtk4::pango::EllipsizeMode::End);
    title_lbl.set_max_width_chars(38);
    title_lbl.add_css_class("tab-title");

    let url_lbl = Label::new(Some(url));
    url_lbl.set_ellipsize(gtk4::pango::EllipsizeMode::End);
    url_lbl.set_max_width_chars(44);
    url_lbl.add_css_class("muted-label");

    let wake_btn = Button::with_label("Wake Tab");
    wake_btn.add_css_class("glass-btn-accent");
    wake_btn.set_halign(Align::Center);
    wake_btn.connect_clicked(move |_| on_wake());

    card.append(&icon);
    card.append(&title_lbl);
    card.append(&url_lbl);
    card.append(&wake_btn);
    outer.append(&card);
    outer
}
