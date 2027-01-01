use crate::config::{Bookmark, HistoryItem};
use gtk4::gdk;
use gtk4::prelude::*;
use gtk4::{
    Align, Box as GtkBox, Entry, EventControllerKey, Label, ListBox, ListBoxRow, Orientation,
    PolicyType, ScrolledWindow, SelectionMode,
};
use std::cell::RefCell;
use std::rc::Rc;

#[derive(Clone)]
pub enum PaletteAction {
    SwitchTab(u64),
    OpenUrl(String),
    NewTab,
    NewPrivateTab,
    ToggleLayout,
    ToggleZen,
    ToggleAdblock,
    ToggleForceDark,
    SuspendInactive,
    OpenSettings,
    ToggleDevTools,
}

#[derive(Clone)]
struct PaletteItem {
    badge: String,
    title: String,
    subtitle: String,
    action: PaletteAction,
}

pub struct PaletteUi {
    pub root: GtkBox,
    entry: Entry,
    items: Rc<RefCell<Vec<PaletteItem>>>,
    filtered: Rc<RefCell<Vec<PaletteItem>>>,
    list: ListBox,
}

impl PaletteUi {
    pub fn new<FExec>(on_exec: FExec) -> Self
    where
        FExec: Fn(PaletteAction) + 'static,
    {
        let on_exec = Rc::new(on_exec);

        let root = GtkBox::new(Orientation::Vertical, 0);
        root.set_halign(Align::Center);
        root.set_valign(Align::Start);
        root.set_margin_top(90);
        root.set_visible(false);

        let card = GtkBox::new(Orientation::Vertical, 8);
        card.add_css_class("glass-palette");
        card.set_width_request(560);
        card.set_margin_start(14);
        card.set_margin_end(14);
        card.set_margin_top(14);
        card.set_margin_bottom(14);

        let inner = GtkBox::new(Orientation::Vertical, 8);
        inner.set_margin_start(12);
        inner.set_margin_end(12);
        inner.set_margin_top(12);
        inner.set_margin_bottom(12);

        let entry = Entry::new();
        entry.add_css_class("glass-omnibar");
        entry.set_placeholder_text(Some("Search tabs, bookmarks, history, or actions…"));

        let list = ListBox::new();
        list.add_css_class("glass-list");
        list.set_selection_mode(SelectionMode::Single);

        let scroller = ScrolledWindow::new();
        scroller.set_policy(PolicyType::Never, PolicyType::Automatic);
        scroller.set_min_content_height(260);
        scroller.set_max_content_height(380);
        scroller.set_child(Some(&list));

        let hint = Label::new(Some("↑/↓ Navigate · Enter Run · Esc Close"));
        hint.add_css_class("muted-label");
        hint.set_halign(Align::End);

        inner.append(&entry);
        inner.append(&scroller);
        inner.append(&hint);
        card.append(&inner);
        root.append(&card);

        let items: Rc<RefCell<Vec<PaletteItem>>> = Rc::new(RefCell::new(Vec::new()));
        let filtered: Rc<RefCell<Vec<PaletteItem>>> = Rc::new(RefCell::new(Vec::new()));

        let rebuild_list = {
            let items = items.clone();
            let filtered = filtered.clone();
            let list = list.clone();
            move |q: &str| {
                while let Some(child) = list.first_child() {
                    list.remove(&child);
                }
                let ql = q.trim().to_lowercase();
                let mut next = Vec::new();
                for it in items.borrow().iter() {
                    if ql.is_empty()
                        || it.title.to_lowercase().contains(&ql)
                        || it.subtitle.to_lowercase().contains(&ql)
                        || it.badge.to_lowercase().contains(&ql)
                    {
                        next.push(it.clone());
                    }
                }
                if !ql.is_empty() {
                    next.push(PaletteItem {
                        badge: "GO".to_string(),
                        title: format!("Open or search \"{q}\""),
                        subtitle: "Navigate in current tab".to_string(),
                        action: PaletteAction::OpenUrl(q.trim().to_string()),
                    });
                }
                for it in next.iter().take(40) {
                    let row = ListBoxRow::new();
                    row.add_css_class("palette-row");
                    let hb = GtkBox::new(Orientation::Horizontal, 10);
                    let badge = Label::new(Some(&it.badge));
                    badge.add_css_class("section-label");
                    badge.set_width_request(52);
                    badge.set_xalign(0.0);

                    let vb = GtkBox::new(Orientation::Vertical, 1);
                    let t = Label::new(Some(&it.title));
                    t.add_css_class("tab-title");
                    t.set_xalign(0.0);
                    t.set_ellipsize(gtk4::pango::EllipsizeMode::End);
                    t.set_max_width_chars(48);

                    let s = Label::new(Some(&it.subtitle));
                    s.add_css_class("muted-label");
                    s.set_xalign(0.0);
                    s.set_ellipsize(gtk4::pango::EllipsizeMode::End);
                    s.set_max_width_chars(56);

                    vb.append(&t);
                    vb.append(&s);
                    hb.append(&badge);
                    hb.append(&vb);
                    row.set_child(Some(&hb));
                    list.append(&row);
                }
                *filtered.borrow_mut() = next;
                if let Some(first) = list.row_at_index(0) {
                    list.select_row(Some(&first));
                }
            }
        };

        {
            let rebuild_list = rebuild_list.clone();
            entry.connect_changed(move |e| {
                rebuild_list(&e.text());
            });
        }

        {
            let root_c = root.clone();
            let filtered = filtered.clone();
            let on_exec = on_exec.clone();
            list.connect_row_activated(move |_l, row| {
                let idx = row.index() as usize;
                if let Some(item) = filtered.borrow().get(idx).cloned() {
                    root_c.set_visible(false);
                    on_exec(item.action);
                }
            });
        }

        {
            let root_c = root.clone();
            let filtered = filtered.clone();
            let list = list.clone();
            let on_exec = on_exec.clone();
            entry.connect_activate(move |_| {
                let idx = list.selected_row().map(|r| r.index() as usize).unwrap_or(0);
                if let Some(item) = filtered.borrow().get(idx).cloned() {
                    root_c.set_visible(false);
                    on_exec(item.action);
                }
            });
        }

        let key_ctrl = EventControllerKey::new();
        {
            let root_c = root.clone();
            let list = list.clone();
            key_ctrl.connect_key_pressed(move |_, key, _, _| match key {
                gdk::Key::Escape => {
                    root_c.set_visible(false);
                    gtk4::glib::Propagation::Stop
                }
                gdk::Key::Down => {
                    let cur = list.selected_row().map(|r| r.index()).unwrap_or(-1);
                    if let Some(next) = list.row_at_index(cur + 1) {
                        list.select_row(Some(&next));
                    }
                    gtk4::glib::Propagation::Stop
                }
                gdk::Key::Up => {
                    let cur = list.selected_row().map(|r| r.index()).unwrap_or(1);
                    if cur > 0 {
                        if let Some(prev) = list.row_at_index(cur - 1) {
                            list.select_row(Some(&prev));
                        }
                    }
                    gtk4::glib::Propagation::Stop
                }
                _ => gtk4::glib::Propagation::Proceed,
            });
        }
        entry.add_controller(key_ctrl);

        Self {
            root,
            entry,
            items,
            filtered,
            list,
        }
    }

    pub fn open(
        &self,
        tabs: Vec<(u64, String, String, bool)>,
        bookmarks: &[Bookmark],
        history: &[HistoryItem],
    ) {
        let mut all = Vec::new();
        // Actions
        let actions = [
            ("ACT", "New Tab", "Open a transparent Liquid Glass tab (Ctrl+T)", PaletteAction::NewTab),
            ("ACT", "New Private Tab", "Ephemeral session, no cookies saved (Ctrl+Shift+N)", PaletteAction::NewPrivateTab),
            ("ACT", "Toggle Sidebar / Top Bar", "Switch between Arc sidebar and Safari pill bar", PaletteAction::ToggleLayout),
            ("ACT", "Toggle Zen Mode", "Hide chrome for distraction-free browsing (Ctrl+Shift+Z)", PaletteAction::ToggleZen),
            ("ACT", "Toggle Ad & Tracker Blocker", "Enable or disable compiled WebKit filter", PaletteAction::ToggleAdblock),
            ("ACT", "Toggle Force Dark Web", "Invert bright websites smoothly", PaletteAction::ToggleForceDark),
            ("ACT", "Suspend Inactive Tabs Now", "Free RAM by hibernating background tabs", PaletteAction::SuspendInactive),
            ("ACT", "Glass Studio Settings", "Customize opacity, radius, colors, search (Ctrl+,)", PaletteAction::OpenSettings),
            ("ACT", "Toggle DevTools", "Inspect page DOM/network (Ctrl+Shift+I)", PaletteAction::ToggleDevTools),
        ];
        for (b, t, s, a) in actions {
            all.push(PaletteItem {
                badge: b.to_string(),
                title: t.to_string(),
                subtitle: s.to_string(),
                action: a,
            });
        }
        // Open tabs
        for (id, title, url, suspended) in tabs {
            all.push(PaletteItem {
                badge: if suspended { "SLEEP" } else { "TAB" }.to_string(),
                title,
                subtitle: url,
                action: PaletteAction::SwitchTab(id),
            });
        }
        // Bookmarks
        for bm in bookmarks {
            all.push(PaletteItem {
                badge: "MARK".to_string(),
                title: bm.title.clone(),
                subtitle: bm.url.clone(),
                action: PaletteAction::OpenUrl(bm.url.clone()),
            });
        }
        // Recent history
        for h in history.iter().rev().take(25) {
            all.push(PaletteItem {
                badge: "HIST".to_string(),
                title: if h.title.is_empty() { h.url.clone() } else { h.title.clone() },
                subtitle: h.url.clone(),
                action: PaletteAction::OpenUrl(h.url.clone()),
            });
        }
        *self.items.borrow_mut() = all;
        self.entry.set_text("");
        self.entry.emit_by_name::<()>("changed", &[]);
        self.root.set_visible(true);
        self.entry.grab_focus();
    }

    pub fn hide(&self) {
        self.root.set_visible(false);
    }

    pub fn is_visible(&self) -> bool {
        self.root.is_visible()
    }
}
