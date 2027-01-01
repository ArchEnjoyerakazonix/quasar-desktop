use crate::adblock::merged_rules_json;
use crate::config::{
    data_dir, default_workspaces, load_bookmarks, load_history, load_session,
    resolve_input_to_url, save_bookmarks, save_history, save_session, Bookmark, BrowserConfig,
    HistoryItem, SessionState, SessionTab, Workspace,
};
use crate::newtab::render_newtab_html;
use crate::palette::{PaletteAction, PaletteUi};
use crate::settings_ui::build_settings_drawer;
use crate::tab::{
    apply_user_styles, apply_web_settings, build_suspended_card, build_webview, clear_box_children,
    update_webview_transparency, TabEntry,
};
use crate::theme::build_gtk_css;
use crate::userscripts::{apply_userscripts, load_userscripts, ParsedUserScript};
use gtk4::gdk;
use gtk4::gio;
use gtk4::glib;
use gtk4::prelude::*;
use gtk4::{
    Align, Application, ApplicationWindow, Box as GtkBox, Button, CssProvider, DragSource,
    DropTarget, Entry, EventControllerKey, Label, Orientation, Overlay, PolicyType, Popover,
    ProgressBar, ScrolledWindow, Stack, WindowHandle,
};
use std::cell::{Cell, RefCell};
use std::fs;
use std::rc::Rc;
use std::time::{Instant, SystemTime, UNIX_EPOCH};
use webkit6::prelude::*;
use webkit6::{NetworkSession, UserContentFilter, UserContentFilterStore, WebView};

fn read_process_tree_rss_mb() -> u64 {
    let my_pid = std::process::id();
    let mut total_kb: u64 = 0;

    let read_rss_kb = |pid: u32| -> u64 {
        let path = format!("/proc/{pid}/status");
        let Ok(txt) = fs::read_to_string(path) else {
            return 0;
        };
        for line in txt.lines() {
            if let Some(rest) = line.strip_prefix("VmRSS:") {
                if let Some(num) = rest.split_whitespace().next() {
                    return num.parse::<u64>().unwrap_or(0);
                }
            }
        }
        0
    };

    total_kb += read_rss_kb(my_pid);

    if let Ok(entries) = fs::read_dir("/proc") {
        for entry in entries.flatten() {
            let name = entry.file_name();
            let Some(s) = name.to_str() else { continue };
            let Ok(pid) = s.parse::<u32>() else { continue };
            if pid == my_pid {
                continue;
            }
            let status_path = format!("/proc/{pid}/status");
            let Ok(txt) = fs::read_to_string(status_path) else {
                continue;
            };
            let is_child = txt.lines().any(|l| {
                l.strip_prefix("PPid:")
                    .and_then(|r| r.trim().parse::<u32>().ok())
                    == Some(my_pid)
            });
            if is_child {
                total_kb += read_rss_kb(pid);
            }
        }
    }
    total_kb / 1024
}

fn now_secs() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

struct BrowserState {
    config: Rc<RefCell<BrowserConfig>>,
    bookmarks: Rc<RefCell<Vec<Bookmark>>>,
    history: Rc<RefCell<Vec<HistoryItem>>>,
    closed_urls: Rc<RefCell<Vec<String>>>,
    tabs: Rc<RefCell<Vec<TabEntry>>>,
    active_tab: Rc<Cell<Option<u64>>>,
    active_workspace: Rc<RefCell<String>>,
    next_id: Rc<Cell<u64>>,
    zen_mode: Rc<Cell<bool>>,
    persistent_session: NetworkSession,
    adblock_filter: Rc<RefCell<Option<UserContentFilter>>>,
    userscripts: Rc<RefCell<Vec<ParsedUserScript>>>,
    css_provider: CssProvider,
    web_stack: Stack,
    sidebar_box: GtkBox,
    sidebar_ws_strip: GtkBox,
    sidebar_tab_list: GtkBox,
    topbar_box: GtkBox,
    topbar_ws_strip: GtkBox,
    topbar_tab_list: GtkBox,
    sidebar_omnibar: Entry,
    topbar_omnibar: Entry,
    progress_bar: ProgressBar,
    ram_label: Label,
    bookmark_btn_sb: Button,
    bookmark_btn_tb: Button,
    find_bar: GtkBox,
    find_entry: Entry,
    downloads_list: GtkBox,
}

impl BrowserState {
    fn reload_css(&self) {
        let css = build_gtk_css(&self.config.borrow());
        self.css_provider.load_from_string(&css);
    }

    fn apply_layout(&self) {
        let cfg = self.config.borrow();
        let zen = self.zen_mode.get();
        let is_sidebar = cfg.layout != "topbar";
        self.sidebar_box.set_visible(!zen && is_sidebar);
        self.topbar_box.set_visible(!zen && !is_sidebar);
        self.sidebar_box.set_width_request(cfg.sidebar_width.clamp(180, 320));
    }

    fn sync_tab_styles(&self) {
        let active = self.active_tab.get();
        let active_ws = self.active_workspace.borrow().clone();
        for tab in self.tabs.borrow().iter() {
            let in_ws = tab.workspace_id == active_ws;
            tab.sidebar_row.set_visible(in_ws);
            tab.topbar_chip.set_visible(in_ws);
            let is_active = Some(tab.id) == active;
            if is_active {
                tab.sidebar_row.add_css_class("tab-row-active");
                tab.topbar_chip.add_css_class("tab-row-active");
            } else {
                tab.sidebar_row.remove_css_class("tab-row-active");
                tab.topbar_chip.remove_css_class("tab-row-active");
            }
            if tab.is_suspended {
                tab.sidebar_row.add_css_class("tab-row-suspended");
                tab.topbar_chip.add_css_class("tab-row-suspended");
                tab.sidebar_badge.set_text("💤");
            } else if tab.is_playing_audio {
                tab.sidebar_row.remove_css_class("tab-row-suspended");
                tab.topbar_chip.remove_css_class("tab-row-suspended");
                tab.sidebar_badge.set_text("♪");
            } else if tab.is_private {
                tab.sidebar_row.remove_css_class("tab-row-suspended");
                tab.topbar_chip.remove_css_class("tab-row-suspended");
                tab.sidebar_badge.set_text("●");
            } else {
                tab.sidebar_row.remove_css_class("tab-row-suspended");
                tab.topbar_chip.remove_css_class("tab-row-suspended");
                tab.sidebar_badge.set_text("");
            }
        }
    }

    fn sync_omnibar(&self) {
        let active = self.active_tab.get();
        let url = self
            .tabs
            .borrow()
            .iter()
            .find(|t| Some(t.id) == active)
            .map(|t| t.url.clone())
            .unwrap_or_default();
        let shown = if url == "quasar://newtab" { "" } else { &url };
        self.sidebar_omnibar.set_text(shown);
        self.topbar_omnibar.set_text(shown);

        let is_bm = self.bookmarks.borrow().iter().any(|b| b.url == url);
        let star = if is_bm { "★" } else { "☆" };
        self.bookmark_btn_sb.set_label(star);
        self.bookmark_btn_tb.set_label(star);
    }

    fn apply_config_to_webviews(&self) {
        let cfg = self.config.borrow().clone();
        let filter = self.adblock_filter.borrow().clone();
        let scripts = self.userscripts.borrow().clone();
        for tab in self.tabs.borrow().iter() {
            if let Some(wv) = &tab.webview {
                apply_web_settings(wv, &cfg);
                if let Some(ucm) = wv.user_content_manager() {
                    ucm.remove_all_filters();
                    if cfg.adblock_enabled {
                        if let Some(ref f) = filter {
                            ucm.add_filter(f);
                        }
                    }
                    apply_user_styles(&ucm, &cfg);
                    apply_userscripts(&ucm, &scripts, cfg.userscripts_enabled);
                }
            }
        }
    }

    fn save_current_session(&self) {
        if !self.config.borrow().restore_session {
            return;
        }
        let tabs = self.tabs.borrow();
        let stabs: Vec<SessionTab> = tabs
            .iter()
            .filter(|t| !t.is_private)
            .map(|t| SessionTab {
                url: t.url.clone(),
                workspace_id: t.workspace_id.clone(),
            })
            .collect();
        let urls: Vec<String> = stabs.iter().map(|t| t.url.clone()).collect();
        let active_id = self.active_tab.get();
        let active_index = tabs
            .iter()
            .filter(|t| !t.is_private)
            .position(|t| Some(t.id) == active_id)
            .unwrap_or(0);
        let active_workspace = self.active_workspace.borrow().clone();
        let _ = save_session(&SessionState {
            urls,
            tabs: stabs,
            active_workspace,
            active_index,
        });
    }
}

fn make_win_controls(window: &ApplicationWindow) -> GtkBox {
    let bx = GtkBox::new(Orientation::Horizontal, 6);
    bx.set_valign(Align::Center);
    let close = Button::new();
    close.add_css_class("win-dot");
    close.add_css_class("win-close");
    close.set_tooltip_text(Some("Close"));
    {
        let w = window.clone();
        close.connect_clicked(move |_| w.close());
    }

    let min = Button::new();
    min.add_css_class("win-dot");
    min.add_css_class("win-min");
    min.set_tooltip_text(Some("Minimize"));
    {
        let w = window.clone();
        min.connect_clicked(move |_| w.minimize());
    }

    let max = Button::new();
    max.add_css_class("win-dot");
    max.add_css_class("win-max");
    max.set_tooltip_text(Some("Maximize"));
    {
        let w = window.clone();
        max.connect_clicked(move |_| {
            if w.is_maximized() {
                w.unmaximize();
            } else {
                w.maximize();
            }
        });
    }

    bx.append(&close);
    bx.append(&min);
    bx.append(&max);
    bx
}

fn compile_adblock(state: &Rc<BrowserState>) {
    let filter_dir = data_dir().join("content-filters");
    let _ = fs::create_dir_all(&filter_dir);
    let store = UserContentFilterStore::new(&filter_dir.to_string_lossy());
    let rules = merged_rules_json();
    let bytes = glib::Bytes::from_owned(rules.into_bytes());
    let st = state.clone();
    store.save(
        "quasar-adblock",
        &bytes,
        gio::Cancellable::NONE,
        move |res| {
            if let Ok(filter) = res {
                *st.adblock_filter.borrow_mut() = Some(filter);
                st.apply_config_to_webviews();
            }
        },
    );
}

fn reorder_tab_before(state: &Rc<BrowserState>, dragged_id: u64, target_id: u64) {
    if dragged_id == target_id {
        return;
    }
    let mut tabs = state.tabs.borrow_mut();
    let Some(from_idx) = tabs.iter().position(|t| t.id == dragged_id) else {
        return;
    };
    let Some(to_idx) = tabs.iter().position(|t| t.id == target_id) else {
        return;
    };
    let target_ws = tabs[to_idx].workspace_id.clone();
    let mut dragged = tabs.remove(from_idx);
    dragged.workspace_id = target_ws;
    let insert_idx = tabs.iter().position(|t| t.id == target_id).unwrap_or(0);
    tabs.insert(insert_idx, dragged);

    let sb_list = &state.sidebar_tab_list;
    let tb_list = &state.topbar_tab_list;
    for i in 0..tabs.len() {
        let prev_sb = if i == 0 {
            None
        } else {
            Some(&tabs[i - 1].sidebar_row)
        };
        sb_list.reorder_child_after(&tabs[i].sidebar_row, prev_sb);
        let prev_tb = if i == 0 {
            None
        } else {
            Some(&tabs[i - 1].topbar_chip)
        };
        tb_list.reorder_child_after(&tabs[i].topbar_chip, prev_tb);
    }
    drop(tabs);
    state.sync_tab_styles();
}

fn move_tab_to_workspace(state: &Rc<BrowserState>, tab_id: u64, ws_id: &str) {
    let was_active = state.active_tab.get() == Some(tab_id);
    if let Some(t) = state.tabs.borrow_mut().iter_mut().find(|x| x.id == tab_id) {
        t.workspace_id = ws_id.to_string();
    }
    if was_active && state.active_workspace.borrow().as_str() != ws_id {
        let fallback = state
            .tabs
            .borrow()
            .iter()
            .find(|t| t.workspace_id == *state.active_workspace.borrow() && t.id != tab_id)
            .map(|t| t.id);
        if let Some(fid) = fallback {
            switch_to_tab(state, fid);
            return;
        }
    }
    state.sync_tab_styles();
}

fn switch_workspace(state: &Rc<BrowserState>, ws_id: &str) {
    *state.active_workspace.borrow_mut() = ws_id.to_string();
    let first_in_ws = state
        .tabs
        .borrow()
        .iter()
        .find(|t| t.workspace_id == ws_id)
        .map(|t| t.id);
    let active_in_ws = state
        .active_tab
        .get()
        .and_then(|aid| {
            state
                .tabs
                .borrow()
                .iter()
                .find(|t| t.id == aid && t.workspace_id == ws_id)
                .map(|t| t.id)
        });
    if let Some(id) = active_in_ws.or(first_in_ws) {
        switch_to_tab(state, id);
    } else {
        create_tab_in_ws(state, "quasar://newtab", ws_id, false, true);
    }
    rebuild_workspace_strips(state);
}

fn attach_tab_dnd(state: &Rc<BrowserState>, widget: &GtkBox, tab_id: u64) {
    // Drag source
    let drag_src = DragSource::new();
    drag_src.set_actions(gdk::DragAction::MOVE);
    drag_src.connect_prepare(move |_, _, _| {
        let val = tab_id.to_string();
        Some(gdk::ContentProvider::for_value(&val.to_value()))
    });
    widget.add_controller(drag_src);

    // Drop target for reordering tabs
    let drop_target = DropTarget::new(glib::Type::STRING, gdk::DragAction::MOVE);
    {
        let w = widget.clone();
        drop_target.connect_enter(move |_, _, _| {
            w.add_css_class("drag-over");
            gdk::DragAction::MOVE
        });
    }
    {
        let w = widget.clone();
        drop_target.connect_leave(move |_| {
            w.remove_css_class("drag-over");
        });
    }
    {
        let st = state.clone();
        let w = widget.clone();
        drop_target.connect_drop(move |_, val, _, _| {
            w.remove_css_class("drag-over");
            if let Ok(s) = val.get::<String>() {
                if let Ok(dragged_id) = s.parse::<u64>() {
                    reorder_tab_before(&st, dragged_id, tab_id);
                    return true;
                }
            }
            false
        });
    }
    widget.add_controller(drop_target);
}

fn rebuild_workspace_strips(state: &Rc<BrowserState>) {
    let active_ws = state.active_workspace.borrow().clone();
    let workspaces = state.config.borrow().workspaces.clone();
    let strips = [
        state.sidebar_ws_strip.clone(),
        state.topbar_ws_strip.clone(),
    ];

    for strip in strips {
        clear_box_children(&strip);
        for ws in &workspaces {
            let btn = Button::new();
            btn.add_css_class("ws-pill");
            if ws.id == active_ws {
                btn.add_css_class("ws-pill-active");
            }
            let inner = GtkBox::new(Orientation::Horizontal, 4);
            let dot = Label::new(Some("●"));
            let css_p = CssProvider::new();
            css_p.load_from_string(&format!("label {{ color: {}; font-size: 9px; }}", ws.color));
            dot.style_context()
                .add_provider(&css_p, gtk4::STYLE_PROVIDER_PRIORITY_APPLICATION);
            let name_lbl = Label::new(Some(&ws.name));
            inner.append(&dot);
            inner.append(&name_lbl);
            btn.set_child(Some(&inner));

            let ws_id = ws.id.clone();
            {
                let st = state.clone();
                let id_c = ws_id.clone();
                btn.connect_clicked(move |_| switch_workspace(&st, &id_c));
            }
            // Drop target: drag any tab onto this workspace pill
            let dt = DropTarget::new(glib::Type::STRING, gdk::DragAction::MOVE);
            {
                let b = btn.clone();
                dt.connect_enter(move |_, _, _| {
                    b.add_css_class("drag-over");
                    gdk::DragAction::MOVE
                });
            }
            {
                let b = btn.clone();
                dt.connect_leave(move |_| {
                    b.remove_css_class("drag-over");
                });
            }
            {
                let st = state.clone();
                let b = btn.clone();
                let id_c = ws_id.clone();
                dt.connect_drop(move |_, val, _, _| {
                    b.remove_css_class("drag-over");
                    if let Ok(s) = val.get::<String>() {
                        if let Ok(tab_id) = s.parse::<u64>() {
                            move_tab_to_workspace(&st, tab_id, &id_c);
                            return true;
                        }
                    }
                    false
                });
            }
            btn.add_controller(dt);
            strip.append(&btn);
        }

        // Add workspace "+" button with popover
        let add_btn = Button::with_label("+");
        add_btn.add_css_class("ws-pill");
        add_btn.set_tooltip_text(Some("New Workspace"));
        let pop = Popover::new();
        pop.set_parent(&add_btn);
        let pbox = GtkBox::new(Orientation::Vertical, 6);
        pbox.set_margin_start(8);
        pbox.set_margin_end(8);
        pbox.set_margin_top(8);
        pbox.set_margin_bottom(8);
        let entry = Entry::new();
        entry.add_css_class("glass-omnibar");
        entry.set_placeholder_text(Some("Workspace name…"));
        let create_btn = Button::with_label("Create");
        create_btn.add_css_class("glass-btn-accent");
        pbox.append(&entry);
        pbox.append(&create_btn);
        pop.set_child(Some(&pbox));

        let do_add = {
            let st = state.clone();
            let ent = entry.clone();
            let p = pop.clone();
            Rc::new(move || {
                let raw = ent.text().trim().to_string();
                if raw.is_empty() {
                    return;
                }
                let palette_colors = ["#64D2FF", "#BF5AF2", "#30D158", "#FF9F0A", "#FF375F", "#FFD60A"];
                let ws_id = format!("ws-{}", now_secs());
                let color = {
                    let mut cfg = st.config.borrow_mut();
                    let c = palette_colors[cfg.workspaces.len() % palette_colors.len()].to_string();
                    cfg.workspaces.push(Workspace {
                        id: ws_id.clone(),
                        name: raw,
                        color: c.clone(),
                    });
                    let _ = cfg.save();
                    c
                };
                let _ = color;
                ent.set_text("");
                p.popdown();
                switch_workspace(&st, &ws_id);
            })
        };
        {
            let f = do_add.clone();
            entry.connect_activate(move |_| f());
        }
        {
            let f = do_add.clone();
            create_btn.connect_clicked(move |_| f());
        }
        {
            let p = pop.clone();
            add_btn.connect_clicked(move |_| p.popup());
        }
        strip.append(&add_btn);
    }
}

fn create_tab(state: &Rc<BrowserState>, raw_url: &str, is_private: bool, make_active: bool) -> u64 {
    let ws = state.active_workspace.borrow().clone();
    create_tab_in_ws(state, raw_url, &ws, is_private, make_active)
}

fn create_tab_in_ws(
    state: &Rc<BrowserState>,
    raw_url: &str,
    workspace_id: &str,
    is_private: bool,
    make_active: bool,
) -> u64 {
    let id = state.next_id.get();
    state.next_id.set(id + 1);
    let url = if raw_url.trim().is_empty() {
        "quasar://newtab".to_string()
    } else {
        raw_url.to_string()
    };
    let title = if url == "quasar://newtab" {
        "New Tab".to_string()
    } else {
        url.clone()
    };

    let container = GtkBox::new(Orientation::Vertical, 0);
    container.set_hexpand(true);
    container.set_vexpand(true);

    // Sidebar tab row
    let sb_row = GtkBox::new(Orientation::Horizontal, 6);
    sb_row.add_css_class("tab-row");
    let sb_title = Label::new(Some(&title));
    sb_title.add_css_class("tab-title");
    sb_title.set_hexpand(true);
    sb_title.set_xalign(0.0);
    sb_title.set_ellipsize(gtk4::pango::EllipsizeMode::End);
    sb_title.set_max_width_chars(20);
    sb_title.set_width_chars(1);
    let sb_badge = Label::new(Some(if is_private { "●" } else { "" }));
    sb_badge.add_css_class("muted-label");
    let sb_close = Button::with_label("×");
    sb_close.add_css_class("glass-icon");
    sb_row.append(&sb_badge);
    sb_row.append(&sb_title);
    sb_row.append(&sb_close);

    // Topbar tab chip (Chromium compact tab)
    let tb_chip = GtkBox::new(Orientation::Horizontal, 6);
    tb_chip.add_css_class("tab-row");
    tb_chip.add_css_class("topbar-tab");
    tb_chip.set_width_request(148);
    let tb_title = Label::new(Some(&title));
    tb_title.add_css_class("tab-title");
    tb_title.set_hexpand(true);
    tb_title.set_xalign(0.0);
    tb_title.set_ellipsize(gtk4::pango::EllipsizeMode::End);
    tb_title.set_max_width_chars(18);
    tb_title.set_width_chars(1);
    let tb_close = Button::with_label("×");
    tb_close.add_css_class("glass-icon");
    tb_chip.append(&tb_title);
    tb_chip.append(&tb_close);

    // Build WebView
    let session = if is_private {
        NetworkSession::new_ephemeral()
    } else {
        state.persistent_session.clone()
    };

    let wv = {
        let st_new = state.clone();
        let st_info = state.clone();
        let cfg = state.config.borrow().clone();
        let filter = state.adblock_filter.borrow().clone();
        let scripts = state.userscripts.borrow().clone();
        let bms = state.bookmarks.borrow().clone();
        build_webview(
            id,
            &url,
            &session,
            &cfg,
            filter.as_ref(),
            &scripts,
            &bms,
            move |new_url| {
                create_tab(&st_new, &new_url, false, true);
            },
            move |tid, opt_uri, opt_title, opt_prog, opt_audio| {
                if let Some(p) = opt_prog {
                    if Some(tid) == st_info.active_tab.get() {
                        st_info.progress_bar.set_fraction(p);
                        st_info.progress_bar.set_visible(p > 0.01 && p < 0.99);
                    }
                }
                let mut changed_url = None;
                let mut title_now = String::new();
                let mut is_priv = false;
                {
                    let mut tabs = st_info.tabs.borrow_mut();
                    if let Some(t) = tabs.iter_mut().find(|x| x.id == tid) {
                        if let Some(u) = opt_uri {
                            if !u.is_empty() && u != "about:blank" {
                                t.url = u.clone();
                                changed_url = Some(u);
                            }
                        }
                        if let Some(ttl) = opt_title {
                            let display = if ttl.is_empty() {
                                if t.url == "quasar://newtab" { "New Tab" } else { &t.url }
                            } else {
                                &ttl
                            };
                            t.title = display.to_string();
                            t.sidebar_title.set_text(display);
                            t.topbar_title.set_text(display);
                        }
                        if let Some(aud) = opt_audio {
                            t.is_playing_audio = aud;
                        }
                        title_now = t.title.clone();
                        is_priv = t.is_private;
                    }
                }
                if let Some(u) = changed_url {
                    if !is_priv && u.starts_with("http") {
                        let mut hist = st_info.history.borrow_mut();
                        if hist.last().map(|h| h.url.as_str()) != Some(u.as_str()) {
                            hist.push(HistoryItem {
                                title: title_now,
                                url: u,
                                visited_at: now_secs(),
                            });
                            let _ = save_history(&hist);
                        }
                    }
                    if Some(tid) == st_info.active_tab.get() {
                        st_info.sync_omnibar();
                    }
                }
                if opt_audio.is_some() {
                    st_info.sync_tab_styles();
                }
            },
        )
    };
    container.append(&wv);

    let entry = TabEntry {
        id,
        workspace_id: workspace_id.to_string(),
        url,
        title,
        is_private,
        is_suspended: false,
        is_playing_audio: false,
        last_active: Instant::now(),
        container: container.clone(),
        webview: Some(wv),
        sidebar_row: sb_row.clone(),
        sidebar_title: sb_title,
        sidebar_badge: sb_badge,
        topbar_chip: tb_chip.clone(),
        topbar_title: tb_title,
    };

    state.web_stack.add_named(&container, Some(&id.to_string()));
    state.sidebar_tab_list.append(&sb_row);
    state.topbar_tab_list.append(&tb_chip);
    attach_tab_dnd(state, &sb_row, id);
    attach_tab_dnd(state, &tb_chip, id);
    state.tabs.borrow_mut().push(entry);

    // Click handlers
    {
        let st = state.clone();
        let g = gtk4::GestureClick::new();
        g.connect_released(move |_, _, _, _| switch_to_tab(&st, id));
        sb_row.add_controller(g);
    }
    {
        let st = state.clone();
        let g = gtk4::GestureClick::new();
        g.connect_released(move |_, _, _, _| switch_to_tab(&st, id));
        tb_chip.add_controller(g);
    }
    {
        let st = state.clone();
        sb_close.connect_clicked(move |_| close_tab(&st, id));
    }
    {
        let st = state.clone();
        tb_close.connect_clicked(move |_| close_tab(&st, id));
    }

    if make_active {
        switch_to_tab(state, id);
    } else {
        state.sync_tab_styles();
    }
    id
}

fn wake_tab(state: &Rc<BrowserState>, tab_id: u64) {
    let (url, is_private, container, is_suspended) = {
        let tabs = state.tabs.borrow();
        let Some(t) = tabs.iter().find(|x| x.id == tab_id) else {
            return;
        };
        (t.url.clone(), t.is_private, t.container.clone(), t.is_suspended)
    };
    if !is_suspended {
        return;
    }

    clear_box_children(&container);
    let session = if is_private {
        NetworkSession::new_ephemeral()
    } else {
        state.persistent_session.clone()
    };
    let st_new = state.clone();
    let st_info = state.clone();
    let cfg = state.config.borrow().clone();
    let filter = state.adblock_filter.borrow().clone();
    let scripts = state.userscripts.borrow().clone();
    let bms = state.bookmarks.borrow().clone();
    let wv = build_webview(
        tab_id,
        &url,
        &session,
        &cfg,
        filter.as_ref(),
        &scripts,
        &bms,
        move |new_url| {
            create_tab(&st_new, &new_url, false, true);
        },
        move |tid, opt_uri, opt_title, opt_prog, opt_audio| {
            if let Some(p) = opt_prog {
                if Some(tid) == st_info.active_tab.get() {
                    st_info.progress_bar.set_fraction(p);
                    st_info.progress_bar.set_visible(p > 0.01 && p < 0.99);
                }
            }
            let mut tabs = st_info.tabs.borrow_mut();
            if let Some(t) = tabs.iter_mut().find(|x| x.id == tid) {
                if let Some(u) = opt_uri {
                    if !u.is_empty() && u != "about:blank" {
                        t.url = u;
                    }
                }
                if let Some(ttl) = opt_title {
                    if !ttl.is_empty() {
                        t.title = ttl.clone();
                        t.sidebar_title.set_text(&ttl);
                        t.topbar_title.set_text(&ttl);
                    }
                }
                if let Some(aud) = opt_audio {
                    t.is_playing_audio = aud;
                }
            }
            drop(tabs);
            if Some(tab_id) == st_info.active_tab.get() {
                st_info.sync_omnibar();
            }
            st_info.sync_tab_styles();
        },
    );
    container.append(&wv);
    if let Some(t) = state.tabs.borrow_mut().iter_mut().find(|x| x.id == tab_id) {
        t.webview = Some(wv);
        t.is_suspended = false;
        t.last_active = Instant::now();
    }
    state.sync_tab_styles();
}

fn suspend_tab(state: &Rc<BrowserState>, tab_id: u64) {
    let (url, title, container) = {
        let mut tabs = state.tabs.borrow_mut();
        let Some(t) = tabs.iter_mut().find(|x| x.id == tab_id) else {
            return;
        };
        if t.is_suspended || t.is_playing_audio || t.url == "quasar://newtab" {
            return;
        }
        t.webview = None;
        t.is_suspended = true;
        (t.url.clone(), t.title.clone(), t.container.clone())
    };
    clear_box_children(&container);
    let st = state.clone();
    let card = build_suspended_card(&url, &title, move || wake_tab(&st, tab_id));
    container.append(&card);
    state.sync_tab_styles();
}

fn suspend_inactive_tabs(state: &Rc<BrowserState>, force_all: bool) {
    let active = state.active_tab.get();
    let mins = state.config.borrow().auto_suspend_minutes;
    let to_suspend: Vec<u64> = state
        .tabs
        .borrow()
        .iter()
        .filter(|t| {
            Some(t.id) != active
                && !t.is_suspended
                && !t.is_playing_audio
                && t.url != "quasar://newtab"
                && (force_all || (mins > 0 && t.last_active.elapsed().as_secs() >= (mins as u64) * 60))
        })
        .map(|t| t.id)
        .collect();
    for id in to_suspend {
        suspend_tab(state, id);
    }
}

fn switch_to_tab(state: &Rc<BrowserState>, tab_id: u64) {
    state.active_tab.set(Some(tab_id));
    let needs_wake = {
        let mut tabs = state.tabs.borrow_mut();
        if let Some(t) = tabs.iter_mut().find(|x| x.id == tab_id) {
            t.last_active = Instant::now();
            t.is_suspended
        } else {
            false
        }
    };
    if needs_wake {
        wake_tab(state, tab_id);
    }
    state.web_stack.set_visible_child_name(&tab_id.to_string());
    state.sync_tab_styles();
    state.sync_omnibar();
}

fn close_tab(state: &Rc<BrowserState>, tab_id: u64) {
    let mut removed_idx = None;
    let mut removed_entry = None;
    {
        let mut tabs = state.tabs.borrow_mut();
        if let Some(idx) = tabs.iter().position(|t| t.id == tab_id) {
            removed_idx = Some(idx);
            removed_entry = Some(tabs.remove(idx));
        }
    }
    if let Some(entry) = removed_entry {
        if !entry.is_private && entry.url != "quasar://newtab" {
            state.closed_urls.borrow_mut().push(entry.url);
        }
        state.web_stack.remove(&entry.container);
        state.sidebar_tab_list.remove(&entry.sidebar_row);
        state.topbar_tab_list.remove(&entry.topbar_chip);
    }

    let remaining: Vec<u64> = state.tabs.borrow().iter().map(|t| t.id).collect();
    if remaining.is_empty() {
        create_tab(state, "quasar://newtab", false, true);
    } else if state.active_tab.get() == Some(tab_id) {
        let pick = removed_idx
            .map(|i| i.min(remaining.len() - 1))
            .unwrap_or(0);
        switch_to_tab(state, remaining[pick]);
    }
}

fn navigate_active(state: &Rc<BrowserState>, input: &str) {
    let target = resolve_input_to_url(input, &state.config.borrow());
    let Some(active_id) = state.active_tab.get() else {
        create_tab(state, &target, false, true);
        return;
    };
    let cfg = state.config.borrow().clone();
    let bms = state.bookmarks.borrow().clone();
    let mut tabs = state.tabs.borrow_mut();
    if let Some(t) = tabs.iter_mut().find(|x| x.id == active_id) {
        t.url = target.clone();
        if let Some(ref wv) = t.webview {
            update_webview_transparency(wv, &target);
            if target == "quasar://newtab" {
                t.title = "New Tab".to_string();
                t.sidebar_title.set_text("New Tab");
                t.topbar_title.set_text("New Tab");
                wv.load_html(&render_newtab_html(&cfg, &bms), None);
            } else {
                wv.load_uri(&target);
            }
        }
    }
    drop(tabs);
    state.sync_omnibar();
}

fn active_webview(state: &Rc<BrowserState>) -> Option<WebView> {
    let active = state.active_tab.get()?;
    state
        .tabs
        .borrow()
        .iter()
        .find(|t| t.id == active)
        .and_then(|t| t.webview.clone())
}

fn toggle_bookmark(state: &Rc<BrowserState>) {
    let Some(active) = state.active_tab.get() else {
        return;
    };
    let (url, title) = {
        let tabs = state.tabs.borrow();
        let Some(t) = tabs.iter().find(|x| x.id == active) else {
            return;
        };
        (t.url.clone(), t.title.clone())
    };
    if !url.starts_with("http") {
        return;
    }
    {
        let mut bms = state.bookmarks.borrow_mut();
        if let Some(pos) = bms.iter().position(|b| b.url == url) {
            bms.remove(pos);
        } else {
            let icon = title.chars().take(2).collect::<String>().to_uppercase();
            bms.push(Bookmark { title, url, icon });
        }
        let _ = save_bookmarks(&bms);
    }
    state.sync_omnibar();
}

pub fn build_browser_window(app: &Application, start_urls: Vec<String>) {
    let config = Rc::new(RefCell::new(BrowserConfig::load()));
    let bookmarks = Rc::new(RefCell::new(load_bookmarks()));
    let history = Rc::new(RefCell::new(load_history()));

    let css_provider = CssProvider::new();
    css_provider.load_from_string(&build_gtk_css(&config.borrow()));
    if let Some(display) = gdk::Display::default() {
        gtk4::style_context_add_provider_for_display(
            &display,
            &css_provider,
            gtk4::STYLE_PROVIDER_PRIORITY_APPLICATION,
        );
    }

    let window = ApplicationWindow::builder()
        .application(app)
        .title("Quasar Glass")
        .default_width(1280)
        .default_height(820)
        .decorated(false)
        .build();
    window.add_css_class("glass-root");

    // Persistent NetworkSession
    let ddir = data_dir();
    let _ = fs::create_dir_all(ddir.join("data"));
    let _ = fs::create_dir_all(ddir.join("cache"));
    let persistent_session = NetworkSession::new(
        Some(ddir.join("data").to_string_lossy().as_ref()),
        Some(ddir.join("cache").to_string_lossy().as_ref()),
    );

    let overlay = Overlay::new();
    overlay.add_css_class("glass-shell");
    window.set_child(Some(&overlay));

    let root_hbox = GtkBox::new(Orientation::Horizontal, 8);
    root_hbox.set_margin_start(8);
    root_hbox.set_margin_end(8);
    root_hbox.set_margin_top(8);
    root_hbox.set_margin_bottom(8);
    overlay.set_child(Some(&root_hbox));

    // ── Sidebar (Arc style, fixed width) ─────────────────────────────────
    let sidebar_box = GtkBox::new(Orientation::Vertical, 8);
    sidebar_box.add_css_class("glass-sidebar");
    sidebar_box.set_hexpand(false);
    sidebar_box.set_width_request(config.borrow().sidebar_width.clamp(180, 320));
    sidebar_box.set_margin_start(0);

    let sb_top_handle = WindowHandle::new();
    let sb_top = GtkBox::new(Orientation::Horizontal, 6);
    sb_top.set_margin_start(10);
    sb_top.set_margin_end(8);
    sb_top.set_margin_top(10);
    let sb_brand = Label::new(Some("Quasar Glass"));
    sb_brand.add_css_class("section-label");
    sb_brand.set_hexpand(true);
    sb_brand.set_xalign(0.0);
    sb_top.append(&make_win_controls(&window));
    sb_top.append(&sb_brand);
    sb_top_handle.set_child(Some(&sb_top));
    sidebar_box.append(&sb_top_handle);

    let sb_nav = GtkBox::new(Orientation::Horizontal, 4);
    sb_nav.set_margin_start(8);
    sb_nav.set_margin_end(8);
    let sb_back = Button::with_label("←");
    sb_back.add_css_class("glass-icon");
    let sb_fwd = Button::with_label("→");
    sb_fwd.add_css_class("glass-icon");
    let sb_reload = Button::with_label("↻");
    sb_reload.add_css_class("glass-icon");
    let sb_bm = Button::with_label("☆");
    sb_bm.add_css_class("glass-icon");
    let sb_spacer = GtkBox::new(Orientation::Horizontal, 0);
    sb_spacer.set_hexpand(true);
    let sb_new = Button::with_label("+");
    sb_new.add_css_class("glass-btn");
    sb_nav.append(&sb_back);
    sb_nav.append(&sb_fwd);
    sb_nav.append(&sb_reload);
    sb_nav.append(&sb_bm);
    sb_nav.append(&sb_spacer);
    sb_nav.append(&sb_new);
    sidebar_box.append(&sb_nav);

    let sidebar_omnibar = Entry::new();
    sidebar_omnibar.add_css_class("glass-omnibar");
    sidebar_omnibar.set_placeholder_text(Some("Search or enter URL…"));
    sidebar_omnibar.set_margin_start(8);
    sidebar_omnibar.set_margin_end(8);
    sidebar_box.append(&sidebar_omnibar);

    let sidebar_ws_scroll = ScrolledWindow::new();
    sidebar_ws_scroll.set_policy(PolicyType::Automatic, PolicyType::Never);
    sidebar_ws_scroll.set_margin_start(6);
    sidebar_ws_scroll.set_margin_end(6);
    let sidebar_ws_strip = GtkBox::new(Orientation::Horizontal, 4);
    sidebar_ws_strip.add_css_class("ws-strip");
    sidebar_ws_scroll.set_child(Some(&sidebar_ws_strip));
    sidebar_box.append(&sidebar_ws_scroll);

    let sb_scroller = ScrolledWindow::new();
    sb_scroller.set_policy(PolicyType::Never, PolicyType::Automatic);
    sb_scroller.set_propagate_natural_width(false);
    sb_scroller.set_vexpand(true);
    sb_scroller.set_margin_start(6);
    sb_scroller.set_margin_end(6);
    let sidebar_tab_list = GtkBox::new(Orientation::Vertical, 4);
    sb_scroller.set_child(Some(&sidebar_tab_list));
    sidebar_box.append(&sb_scroller);

    let sb_footer = GtkBox::new(Orientation::Horizontal, 4);
    sb_footer.set_margin_start(8);
    sb_footer.set_margin_end(8);
    sb_footer.set_margin_bottom(8);
    let ram_label = Label::new(Some("RAM …"));
    ram_label.add_css_class("muted-label");
    ram_label.set_hexpand(true);
    ram_label.set_xalign(0.0);
    let dl_btn = Button::with_label("↓");
    dl_btn.add_css_class("glass-icon");
    dl_btn.set_tooltip_text(Some("Downloads"));
    let pal_btn = Button::with_label("⌘");
    pal_btn.add_css_class("glass-icon");
    pal_btn.set_tooltip_text(Some("Command Palette (Ctrl+K)"));
    let set_btn = Button::with_label("⚙");
    set_btn.add_css_class("glass-icon");
    set_btn.set_tooltip_text(Some("Glass Studio (Ctrl+,)"));
    sb_footer.append(&ram_label);
    sb_footer.append(&dl_btn);
    sb_footer.append(&pal_btn);
    sb_footer.append(&set_btn);
    sidebar_box.append(&sb_footer);

    // ── Right column (Topbar + Web Stack) ─────────────────────────────────
    let right_col = GtkBox::new(Orientation::Vertical, 8);
    right_col.set_hexpand(true);
    right_col.set_vexpand(true);

    // ── Topbar (Chromium 2-row Liquid Glass header) ───────────────────────
    let topbar_box = GtkBox::new(Orientation::Vertical, 4);
    topbar_box.add_css_class("glass-topbar");
    topbar_box.set_margin_start(0);
    topbar_box.set_margin_end(0);

    // Row 1: Compact Chromium tab strip + "+" + drag space + window controls on right
    let tb_tabs_row = GtkBox::new(Orientation::Horizontal, 4);
    tb_tabs_row.set_margin_start(8);
    tb_tabs_row.set_margin_end(8);
    tb_tabs_row.set_margin_top(5);
    tb_tabs_row.set_hexpand(true);

    // Keep workspace strip off-screen/hidden in Chromium mode (no Main/Work/Chill clutter)
    let topbar_ws_strip = GtkBox::new(Orientation::Horizontal, 4);
    topbar_ws_strip.add_css_class("ws-strip");
    topbar_ws_strip.set_visible(false);

    let tb_scroller = ScrolledWindow::new();
    tb_scroller.set_policy(PolicyType::Automatic, PolicyType::Never);
    tb_scroller.set_propagate_natural_height(true);
    tb_scroller.set_hexpand(false);
    let topbar_tab_list = GtkBox::new(Orientation::Horizontal, 4);
    tb_scroller.set_child(Some(&topbar_tab_list));

    let tb_new = Button::with_label("+");
    tb_new.add_css_class("glass-icon");
    tb_new.set_tooltip_text(Some("New Tab (Ctrl+T)"));

    let tb_drag_spacer = WindowHandle::new();
    let tb_spacer_box = GtkBox::new(Orientation::Horizontal, 0);
    tb_spacer_box.set_hexpand(true);
    tb_drag_spacer.set_child(Some(&tb_spacer_box));

    let tb_win_controls = make_win_controls(&window);

    tb_tabs_row.append(&tb_scroller);
    tb_tabs_row.append(&tb_new);
    tb_tabs_row.append(&tb_drag_spacer);
    tb_tabs_row.append(&tb_win_controls);

    // Row 2: Nav buttons + Full-width pill Omnibar + minimal right icons
    let tb_nav_row = GtkBox::new(Orientation::Horizontal, 6);
    tb_nav_row.set_margin_start(8);
    tb_nav_row.set_margin_end(8);
    tb_nav_row.set_margin_bottom(6);
    tb_nav_row.set_hexpand(true);

    let tb_back = Button::with_label("←");
    tb_back.add_css_class("glass-icon");
    let tb_fwd = Button::with_label("→");
    tb_fwd.add_css_class("glass-icon");
    let tb_reload = Button::with_label("↻");
    tb_reload.add_css_class("glass-icon");

    let topbar_omnibar = Entry::new();
    topbar_omnibar.add_css_class("glass-omnibar");
    topbar_omnibar.set_placeholder_text(Some("Search Google or type a URL"));
    topbar_omnibar.set_hexpand(true);

    let tb_bm = Button::with_label("☆");
    tb_bm.add_css_class("glass-icon");
    tb_bm.set_tooltip_text(Some("Bookmark"));
    let tb_dl = Button::with_label("↓");
    tb_dl.add_css_class("glass-icon");
    tb_dl.set_tooltip_text(Some("Downloads"));
    let tb_pal = Button::with_label("⌘");
    tb_pal.add_css_class("glass-icon");
    tb_pal.set_tooltip_text(Some("Command Palette (Ctrl+K)"));
    let tb_set = Button::with_label("⋮");
    tb_set.add_css_class("glass-icon");
    tb_set.set_tooltip_text(Some("Customize & Settings (Ctrl+,)"));

    tb_nav_row.append(&tb_back);
    tb_nav_row.append(&tb_fwd);
    tb_nav_row.append(&tb_reload);
    tb_nav_row.append(&topbar_omnibar);
    tb_nav_row.append(&tb_bm);
    tb_nav_row.append(&tb_dl);
    tb_nav_row.append(&tb_pal);
    tb_nav_row.append(&tb_set);

    topbar_box.append(&tb_tabs_row);
    topbar_box.append(&tb_nav_row);

    let progress_bar = ProgressBar::new();
    progress_bar.add_css_class("glass-progress");
    progress_bar.set_visible(false);

    let web_frame = GtkBox::new(Orientation::Vertical, 0);
    web_frame.add_css_class("glass-web-frame");
    web_frame.set_hexpand(true);
    web_frame.set_vexpand(true);
    web_frame.set_overflow(gtk4::Overflow::Hidden);

    let web_stack = Stack::new();
    web_stack.set_hexpand(true);
    web_stack.set_vexpand(true);
    web_frame.append(&progress_bar);
    web_frame.append(&web_stack);

    right_col.append(&topbar_box);
    right_col.append(&web_frame);
    root_hbox.append(&sidebar_box);
    root_hbox.append(&right_col);

    // ── Downloads Popover ─────────────────────────────────────────────────
    let dl_pop = Popover::new();
    dl_pop.set_parent(&dl_btn);
    let dl_wrap = GtkBox::new(Orientation::Vertical, 8);
    dl_wrap.set_width_request(280);
    dl_wrap.set_margin_start(8);
    dl_wrap.set_margin_end(8);
    dl_wrap.set_margin_top(8);
    dl_wrap.set_margin_bottom(8);
    let dl_hdr = Label::new(Some("DOWNLOADS"));
    dl_hdr.add_css_class("section-label");
    dl_hdr.set_xalign(0.0);
    let downloads_list = GtkBox::new(Orientation::Vertical, 6);
    let dl_empty = Label::new(Some("No downloads yet"));
    dl_empty.add_css_class("muted-label");
    downloads_list.append(&dl_empty);
    let dl_open_dir = Button::with_label("Open Downloads Folder");
    dl_open_dir.add_css_class("glass-btn");
    dl_open_dir.connect_clicked(|_| {
        if let Some(home) = std::env::var_os("HOME") {
            let p = std::path::PathBuf::from(home).join("Downloads");
            let _ = std::process::Command::new("xdg-open").arg(p).spawn();
        }
    });
    dl_wrap.append(&dl_hdr);
    dl_wrap.append(&downloads_list);
    dl_wrap.append(&dl_open_dir);
    dl_pop.set_child(Some(&dl_wrap));
    {
        let dl_pop_c = dl_pop.clone();
        let dl_btn_c = dl_btn.clone();
        dl_btn.connect_clicked(move |_| {
            if dl_pop_c.parent().as_ref() != Some(dl_btn_c.upcast_ref::<gtk4::Widget>()) {
                dl_pop_c.unparent();
                dl_pop_c.set_parent(&dl_btn_c);
            }
            dl_pop_c.popup();
        });
    }

    // ── Find Bar overlay ──────────────────────────────────────────────────
    let find_bar = GtkBox::new(Orientation::Horizontal, 6);
    find_bar.add_css_class("glass-findbar");
    find_bar.set_halign(Align::End);
    find_bar.set_valign(Align::Start);
    find_bar.set_margin_top(18);
    find_bar.set_margin_end(20);
    find_bar.set_visible(false);
    let find_entry = Entry::new();
    find_entry.add_css_class("glass-omnibar");
    find_entry.set_placeholder_text(Some("Find in page…"));
    find_entry.set_width_request(190);
    let find_prev = Button::with_label("↑");
    find_prev.add_css_class("glass-icon");
    let find_next = Button::with_label("↓");
    find_next.add_css_class("glass-icon");
    let find_close = Button::with_label("×");
    find_close.add_css_class("glass-icon");
    find_bar.append(&find_entry);
    find_bar.append(&find_prev);
    find_bar.append(&find_next);
    find_bar.append(&find_close);
    overlay.add_overlay(&find_bar);

    let initial_ws = config
        .borrow()
        .workspaces
        .first()
        .map(|w| w.id.clone())
        .unwrap_or_else(|| "main".to_string());
    if config.borrow().workspaces.is_empty() {
        config.borrow_mut().workspaces = default_workspaces();
    }
    let loaded_scripts = Rc::new(RefCell::new(load_userscripts()));

    let state = Rc::new(BrowserState {
        config: config.clone(),
        bookmarks: bookmarks.clone(),
        history: history.clone(),
        closed_urls: Rc::new(RefCell::new(Vec::new())),
        tabs: Rc::new(RefCell::new(Vec::new())),
        active_tab: Rc::new(Cell::new(None)),
        active_workspace: Rc::new(RefCell::new(initial_ws)),
        next_id: Rc::new(Cell::new(1)),
        zen_mode: Rc::new(Cell::new(false)),
        persistent_session: persistent_session.clone(),
        adblock_filter: Rc::new(RefCell::new(None)),
        userscripts: loaded_scripts,
        css_provider,
        web_stack,
        sidebar_box,
        sidebar_ws_strip,
        sidebar_tab_list,
        topbar_box,
        topbar_ws_strip,
        topbar_tab_list,
        sidebar_omnibar: sidebar_omnibar.clone(),
        topbar_omnibar: topbar_omnibar.clone(),
        progress_bar,
        ram_label: ram_label.clone(),
        bookmark_btn_sb: sb_bm.clone(),
        bookmark_btn_tb: tb_bm.clone(),
        find_bar: find_bar.clone(),
        find_entry: find_entry.clone(),
        downloads_list: downloads_list.clone(),
    });
    state.apply_layout();
    rebuild_workspace_strips(&state);

    // ── Compile AdBlock filter asynchronously ─────────────────────────────
    compile_adblock(&state);

    // ── Hook Downloads ────────────────────────────────────────────────────
    {
        let st = state.clone();
        persistent_session.connect_download_started(move |_sess, dl| {
            let suggested = dl
                .request()
                .and_then(|r| r.uri())
                .map(|u| {
                    u.rsplit('/')
                        .next()
                        .unwrap_or("download")
                        .split('?')
                        .next()
                        .unwrap_or("download")
                        .to_string()
                })
                .filter(|s| !s.is_empty())
                .unwrap_or_else(|| "download".to_string());

            let dl_dir = std::env::var_os("HOME")
                .map(|h| std::path::PathBuf::from(h).join("Downloads"))
                .unwrap_or_else(|| std::path::PathBuf::from("."));
            let _ = fs::create_dir_all(&dl_dir);
            let target = dl_dir.join(&suggested);
            let dest_uri = format!("file://{}", target.to_string_lossy());
            dl.set_destination(&dest_uri);

            let row = GtkBox::new(Orientation::Vertical, 2);
            let lbl = Label::new(Some(&suggested));
            lbl.set_xalign(0.0);
            lbl.set_ellipsize(gtk4::pango::EllipsizeMode::End);
            let pb = ProgressBar::new();
            pb.add_css_class("glass-progress");
            row.append(&lbl);
            row.append(&pb);
            st.downloads_list.append(&row);

            let pb_c = pb.clone();
            dl.connect_estimated_progress_notify(move |d| {
                pb_c.set_fraction(d.estimated_progress());
            });
        });
    }

    // ── Settings Drawer ───────────────────────────────────────────────────
    let settings_drawer = build_settings_drawer(
        config.clone(),
        {
            let st = state.clone();
            move |layout_changed| {
                st.reload_css();
                if layout_changed {
                    st.apply_layout();
                }
                st.apply_config_to_webviews();
            }
        },
        {
            let st = state.clone();
            move || suspend_inactive_tabs(&st, true)
        },
        {
            let st = state.clone();
            move || {
                let scripts = load_userscripts();
                let count = scripts.len();
                *st.userscripts.borrow_mut() = scripts;
                st.apply_config_to_webviews();
                count
            }
        },
        {
            let st = state.clone();
            move || compile_adblock(&st)
        },
    );
    overlay.add_overlay(&settings_drawer);

    // ── Command Palette ───────────────────────────────────────────────────
    let palette = Rc::new(PaletteUi::new({
        let st = state.clone();
        let sd = settings_drawer.clone();
        move |act| match act {
            PaletteAction::SwitchTab(id) => switch_to_tab(&st, id),
            PaletteAction::OpenUrl(u) => navigate_active(&st, &u),
            PaletteAction::NewTab => {
                create_tab(&st, "quasar://newtab", false, true);
            }
            PaletteAction::NewPrivateTab => {
                create_tab(&st, "quasar://newtab", true, true);
            }
            PaletteAction::ToggleLayout => {
                {
                    let mut c = st.config.borrow_mut();
                    c.layout = if c.layout == "topbar" {
                        "sidebar".to_string()
                    } else {
                        "topbar".to_string()
                    };
                    let _ = c.save();
                }
                st.apply_layout();
            }
            PaletteAction::ToggleZen => {
                st.zen_mode.set(!st.zen_mode.get());
                st.apply_layout();
            }
            PaletteAction::ToggleAdblock => {
                {
                    let mut c = st.config.borrow_mut();
                    c.adblock_enabled = !c.adblock_enabled;
                    let _ = c.save();
                }
                st.apply_config_to_webviews();
            }
            PaletteAction::ToggleForceDark => {
                {
                    let mut c = st.config.borrow_mut();
                    c.force_dark_web = !c.force_dark_web;
                    let _ = c.save();
                }
                st.apply_config_to_webviews();
            }
            PaletteAction::SuspendInactive => suspend_inactive_tabs(&st, true),
            PaletteAction::OpenSettings => sd.set_visible(!sd.is_visible()),
            PaletteAction::ToggleDevTools => {
                if let Some(wv) = active_webview(&st) {
                    if let Some(ins) = wv.inspector() {
                        ins.show();
                    }
                }
            }
        }
    }));
    overlay.add_overlay(&palette.root);

    // ── Button & Entry wiring ─────────────────────────────────────────────
    for b in [&sb_back, &tb_back] {
        let st = state.clone();
        b.connect_clicked(move |_| {
            if let Some(wv) = active_webview(&st) {
                wv.go_back();
            }
        });
    }
    for b in [&sb_fwd, &tb_fwd] {
        let st = state.clone();
        b.connect_clicked(move |_| {
            if let Some(wv) = active_webview(&st) {
                wv.go_forward();
            }
        });
    }
    for b in [&sb_reload, &tb_reload] {
        let st = state.clone();
        b.connect_clicked(move |_| {
            if let Some(wv) = active_webview(&st) {
                wv.reload();
            }
        });
    }
    for b in [&sb_bm, &tb_bm] {
        let st = state.clone();
        b.connect_clicked(move |_| toggle_bookmark(&st));
    }
    for b in [&sb_new, &tb_new] {
        let st = state.clone();
        b.connect_clicked(move |_| {
            create_tab(&st, "quasar://newtab", false, true);
        });
    }
    for b in [&set_btn, &tb_set] {
        let sd = settings_drawer.clone();
        b.connect_clicked(move |_| sd.set_visible(!sd.is_visible()));
    }
    {
        let dl_pop_c = dl_pop.clone();
        let tb_dl_c = tb_dl.clone();
        tb_dl.connect_clicked(move |_| {
            if dl_pop_c.parent().as_ref() != Some(tb_dl_c.upcast_ref::<gtk4::Widget>()) {
                dl_pop_c.unparent();
                dl_pop_c.set_parent(&tb_dl_c);
            }
            dl_pop_c.popup();
        });
    }
    {
        for b in [&pal_btn, &tb_pal] {
            let st_c = state.clone();
            let pal_c = palette.clone();
            b.connect_clicked(move |_| {
                let tabs_meta = st_c
                    .tabs
                    .borrow()
                    .iter()
                    .map(|t| (t.id, t.title.clone(), t.url.clone(), t.is_suspended))
                    .collect();
                pal_c.open(tabs_meta, &st_c.bookmarks.borrow(), &st_c.history.borrow());
            });
        }
    }
    for entry in [&sidebar_omnibar, &topbar_omnibar] {
        let st = state.clone();
        entry.connect_activate(move |e| navigate_active(&st, &e.text()));
    }

    // Find bar wiring
    {
        let st = state.clone();
        find_entry.connect_changed(move |e| {
            if let Some(wv) = active_webview(&st) {
                if let Some(fc) = wv.find_controller() {
                    let q = e.text();
                    if q.is_empty() {
                        fc.search_finish();
                    } else {
                        fc.search(&q, webkit6::FindOptions::CASE_INSENSITIVE.bits(), 1000);
                    }
                }
            }
        });
    }
    {
        let st = state.clone();
        find_next.connect_clicked(move |_| {
            if let Some(wv) = active_webview(&st) {
                if let Some(fc) = wv.find_controller() {
                    fc.search_next();
                }
            }
        });
    }
    {
        let st = state.clone();
        find_prev.connect_clicked(move |_| {
            if let Some(wv) = active_webview(&st) {
                if let Some(fc) = wv.find_controller() {
                    fc.search_previous();
                }
            }
        });
    }
    {
        let fb = find_bar.clone();
        let st = state.clone();
        find_close.connect_clicked(move |_| {
            fb.set_visible(false);
            if let Some(wv) = active_webview(&st) {
                if let Some(fc) = wv.find_controller() {
                    fc.search_finish();
                }
            }
        });
    }

    // ── Global Keyboard Shortcuts ─────────────────────────────────────────
    let key_ctrl = EventControllerKey::new();
    key_ctrl.set_propagation_phase(gtk4::PropagationPhase::Capture);
    {
        let st = state.clone();
        let pal = palette.clone();
        let sd = settings_drawer.clone();
        let w = window.clone();
        key_ctrl.connect_key_pressed(move |_, key, _, mods| {
            let ctrl = mods.contains(gdk::ModifierType::CONTROL_MASK);
            let shift = mods.contains(gdk::ModifierType::SHIFT_MASK);
            let alt = mods.contains(gdk::ModifierType::ALT_MASK);

            if key == gdk::Key::Escape {
                if pal.is_visible() {
                    pal.hide();
                    return glib::Propagation::Stop;
                }
                if sd.is_visible() {
                    sd.set_visible(false);
                    return glib::Propagation::Stop;
                }
                if st.find_bar.is_visible() {
                    st.find_bar.set_visible(false);
                    return glib::Propagation::Stop;
                }
            }

            if key == gdk::Key::F11 {
                if w.is_fullscreen() {
                    w.unfullscreen();
                } else {
                    w.fullscreen();
                }
                return glib::Propagation::Stop;
            }
            if key == gdk::Key::F5 {
                if let Some(wv) = active_webview(&st) {
                    if ctrl { wv.reload_bypass_cache(); } else { wv.reload(); }
                }
                return glib::Propagation::Stop;
            }

            if alt && key == gdk::Key::Left {
                if let Some(wv) = active_webview(&st) { wv.go_back(); }
                return glib::Propagation::Stop;
            }
            if alt && key == gdk::Key::Right {
                if let Some(wv) = active_webview(&st) { wv.go_forward(); }
                return glib::Propagation::Stop;
            }

            if ctrl {
                match key {
                    gdk::Key::t if !shift => {
                        create_tab(&st, "quasar://newtab", false, true);
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::T if shift => {
                        if let Some(u) = st.closed_urls.borrow_mut().pop() {
                            create_tab(&st, &u, false, true);
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::N if shift => {
                        create_tab(&st, "quasar://newtab", true, true);
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::w => {
                        if let Some(id) = st.active_tab.get() {
                            close_tab(&st, id);
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::l => {
                        if st.config.borrow().layout == "topbar" {
                            st.topbar_omnibar.grab_focus();
                            st.topbar_omnibar.select_region(0, -1);
                        } else {
                            st.sidebar_omnibar.grab_focus();
                            st.sidebar_omnibar.select_region(0, -1);
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::k | gdk::Key::P => {
                        if pal.is_visible() {
                            pal.hide();
                        } else {
                            let tabs_meta = st
                                .tabs
                                .borrow()
                                .iter()
                                .map(|t| (t.id, t.title.clone(), t.url.clone(), t.is_suspended))
                                .collect();
                            pal.open(tabs_meta, &st.bookmarks.borrow(), &st.history.borrow());
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::f => {
                        st.find_bar.set_visible(true);
                        st.find_entry.grab_focus();
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::r if !shift => {
                        if let Some(wv) = active_webview(&st) { wv.reload(); }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::R if shift => {
                        if let Some(wv) = active_webview(&st) { wv.reload_bypass_cache(); }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::b => {
                        let mut c = st.config.borrow_mut();
                        c.layout = if c.layout == "topbar" { "sidebar".into() } else { "topbar".into() };
                        let _ = c.save();
                        drop(c);
                        st.apply_layout();
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::comma => {
                        sd.set_visible(!sd.is_visible());
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::Z if shift => {
                        st.zen_mode.set(!st.zen_mode.get());
                        st.apply_layout();
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::S if shift => {
                        suspend_inactive_tabs(&st, true);
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::I if shift => {
                        if let Some(wv) = active_webview(&st) {
                            if let Some(ins) = wv.inspector() { ins.show(); }
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::plus | gdk::Key::equal => {
                        if let Some(wv) = active_webview(&st) {
                            wv.set_zoom_level((wv.zoom_level() + 0.1).min(2.5));
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::minus => {
                        if let Some(wv) = active_webview(&st) {
                            wv.set_zoom_level((wv.zoom_level() - 0.1).max(0.5));
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::_0 => {
                        if let Some(wv) = active_webview(&st) {
                            wv.set_zoom_level(st.config.borrow().default_zoom);
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::Tab => {
                        let ids: Vec<u64> = st.tabs.borrow().iter().map(|t| t.id).collect();
                        if ids.len() > 1 {
                            let cur = st.active_tab.get().and_then(|a| ids.iter().position(|x| *x == a)).unwrap_or(0);
                            let next = if shift {
                                (cur + ids.len() - 1) % ids.len()
                            } else {
                                (cur + 1) % ids.len()
                            };
                            switch_to_tab(&st, ids[next]);
                        }
                        return glib::Propagation::Stop;
                    }
                    gdk::Key::_1
                    | gdk::Key::_2
                    | gdk::Key::_3
                    | gdk::Key::_4
                    | gdk::Key::_5
                    | gdk::Key::_6
                    | gdk::Key::_7
                    | gdk::Key::_8
                    | gdk::Key::_9 => {
                        let idx = match key {
                            gdk::Key::_1 => 0,
                            gdk::Key::_2 => 1,
                            gdk::Key::_3 => 2,
                            gdk::Key::_4 => 3,
                            gdk::Key::_5 => 4,
                            gdk::Key::_6 => 5,
                            gdk::Key::_7 => 6,
                            gdk::Key::_8 => 7,
                            _ => 8,
                        };
                        let ids: Vec<u64> = st.tabs.borrow().iter().map(|t| t.id).collect();
                        if !ids.is_empty() {
                            let target = if idx == 8 { ids[ids.len() - 1] } else { ids.get(idx).copied().unwrap_or(ids[0]) };
                            switch_to_tab(&st, target);
                        }
                        return glib::Propagation::Stop;
                    }
                    _ => {}
                }
            }
            glib::Propagation::Proceed
        });
    }
    window.add_controller(key_ctrl);

    // ── Background timers: live RAM readout (5s) + auto-suspend (60s) ────
    {
        let lbl = ram_label.clone();
        lbl.set_text(&format!("{} MB", read_process_tree_rss_mb()));
        glib::timeout_add_seconds_local(5, move || {
            lbl.set_text(&format!("{} MB", read_process_tree_rss_mb()));
            glib::ControlFlow::Continue
        });
    }
    {
        let st = state.clone();
        glib::timeout_add_seconds_local(60, move || {
            suspend_inactive_tabs(&st, false);
            glib::ControlFlow::Continue
        });
    }

    // ── Save session on close ─────────────────────────────────────────────
    {
        let st = state.clone();
        window.connect_close_request(move |_| {
            st.save_current_session();
            glib::Propagation::Proceed
        });
    }

    // ── Initial tabs ──────────────────────────────────────────────────────
    if !start_urls.is_empty() {
        for (i, u) in start_urls.iter().enumerate() {
            create_tab(&state, u, false, i == 0);
        }
    } else if config.borrow().restore_session {
        let sess = load_session();
        if !sess.tabs.is_empty() {
            let ws_valid = config
                .borrow()
                .workspaces
                .iter()
                .any(|w| w.id == sess.active_workspace);
            if ws_valid {
                *state.active_workspace.borrow_mut() = sess.active_workspace.clone();
            }
            let active_idx = sess.active_index.min(sess.tabs.len() - 1);
            for (i, st) in sess.tabs.iter().enumerate() {
                let ws_ok = config
                    .borrow()
                    .workspaces
                    .iter()
                    .any(|w| w.id == st.workspace_id);
                let ws_id = if ws_ok {
                    st.workspace_id.as_str()
                } else {
                    "main"
                };
                create_tab_in_ws(&state, &st.url, ws_id, false, i == active_idx);
            }
            rebuild_workspace_strips(&state);
        } else if !sess.urls.is_empty() {
            let active_idx = sess.active_index.min(sess.urls.len() - 1);
            for (i, u) in sess.urls.iter().enumerate() {
                create_tab(&state, u, false, i == active_idx);
            }
        } else {
            let hp = config.borrow().homepage.clone();
            create_tab(&state, &hp, false, true);
        }
    } else {
        let hp = config.borrow().homepage.clone();
        create_tab(&state, &hp, false, true);
    }

    window.present();
}
