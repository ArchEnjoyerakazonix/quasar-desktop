use crate::adblock::{download_easylist, easylist_stats, import_easylist_file};
use crate::config::{user_css_path, userscripts_dir, web_user_css_path, BrowserConfig};
use gtk4::glib;
use gtk4::prelude::*;
use gtk4::{
    Align, Box as GtkBox, Button, DropDown, Entry, FileDialog, Label, Orientation, PolicyType,
    Scale, ScrolledWindow, StringList, Switch,
};
use std::cell::RefCell;
use std::fs;
use std::rc::Rc;
use std::sync::mpsc;
use std::time::Duration;

fn make_section(title: &str) -> Label {
    let l = Label::new(Some(title));
    l.add_css_class("section-label");
    l.set_xalign(0.0);
    l.set_margin_top(10);
    l
}

fn make_slider_row(
    title: &str,
    min: f64,
    max: f64,
    step: f64,
    initial: f64,
) -> (GtkBox, Scale) {
    let row = GtkBox::new(Orientation::Vertical, 2);
    let head = GtkBox::new(Orientation::Horizontal, 6);
    let lbl = Label::new(Some(title));
    lbl.set_xalign(0.0);
    lbl.set_hexpand(true);
    let val = Label::new(Some(&format!("{initial:.2}")));
    val.add_css_class("muted-label");
    head.append(&lbl);
    head.append(&val);

    let scale = Scale::with_range(Orientation::Horizontal, min, max, step);
    scale.set_draw_value(false);
    scale.set_value(initial);
    let val_c = val.clone();
    scale.connect_value_changed(move |s| {
        if step >= 1.0 {
            val_c.set_text(&format!("{:.0}", s.value()));
        } else {
            val_c.set_text(&format!("{:.2}", s.value()));
        }
    });
    if step >= 1.0 {
        val.set_text(&format!("{initial:.0}"));
    }

    row.append(&head);
    row.append(&scale);
    (row, scale)
}

fn make_switch_row(title: &str, initial: bool) -> (GtkBox, Switch) {
    let row = GtkBox::new(Orientation::Horizontal, 8);
    let lbl = Label::new(Some(title));
    lbl.set_xalign(0.0);
    lbl.set_hexpand(true);
    let sw = Switch::new();
    sw.set_active(initial);
    sw.set_valign(Align::Center);
    row.append(&lbl);
    row.append(&sw);
    (row, sw)
}

fn open_file_in_editor(path: &std::path::Path) {
    if let Some(parent) = path.parent() {
        let _ = fs::create_dir_all(parent);
    }
    if !path.exists() {
        let _ = fs::write(path, "/* Custom CSS for Quasar Glass */\n");
    }
    let _ = std::process::Command::new("xdg-open").arg(path).spawn();
}

pub fn build_settings_drawer<FApply, FSuspend, FReloadScripts, FReloadAdblock>(
    config: Rc<RefCell<BrowserConfig>>,
    on_apply: FApply,
    on_suspend_now: FSuspend,
    on_reload_scripts: FReloadScripts,
    on_reload_adblock: FReloadAdblock,
) -> GtkBox
where
    FApply: Fn(bool) + 'static, // bool = rebuild layout needed
    FSuspend: Fn() + 'static,
    FReloadScripts: Fn() -> usize + 'static,
    FReloadAdblock: Fn() + 'static,
{
    let on_apply = Rc::new(on_apply);
    let on_suspend_now = Rc::new(on_suspend_now);
    let on_reload_scripts = Rc::new(on_reload_scripts);
    let on_reload_adblock = Rc::new(on_reload_adblock);

    let drawer = GtkBox::new(Orientation::Vertical, 0);
    drawer.add_css_class("glass-drawer");
    drawer.set_width_request(350);
    drawer.set_halign(Align::End);
    drawer.set_valign(Align::Fill);
    drawer.set_margin_top(10);
    drawer.set_margin_bottom(10);
    drawer.set_margin_end(10);
    drawer.set_visible(false);

    let header = GtkBox::new(Orientation::Horizontal, 8);
    header.set_margin_start(14);
    header.set_margin_end(10);
    header.set_margin_top(12);
    header.set_margin_bottom(8);
    let title = Label::new(Some("Glass Studio"));
    title.set_xalign(0.0);
    title.set_hexpand(true);
    let close_btn = Button::with_label("×");
    close_btn.add_css_class("glass-icon");
    let drawer_c = drawer.clone();
    close_btn.connect_clicked(move |_| drawer_c.set_visible(false));
    header.append(&title);
    header.append(&close_btn);
    drawer.append(&header);

    let scroller = ScrolledWindow::new();
    scroller.set_policy(PolicyType::Never, PolicyType::Automatic);
    scroller.set_vexpand(true);

    let col = GtkBox::new(Orientation::Vertical, 8);
    col.set_margin_start(14);
    col.set_margin_end(14);
    col.set_margin_bottom(14);

    // Presets
    col.append(&make_section("PRESETS"));
    let preset_box = GtkBox::new(Orientation::Vertical, 5);
    let presets = [
        ("liquid-glass-dark", "Liquid Glass Dark"),
        ("liquid-glass-light", "Liquid Glass Light"),
        ("crystal-clear", "Crystal Clear"),
        ("midnight", "Midnight"),
        ("quasar-sync", "Sync with Quasar Desktop"),
    ];
    for (id, label) in presets {
        let btn = Button::with_label(label);
        btn.add_css_class("glass-btn");
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        btn.connect_clicked(move |_| {
            {
                let mut c = cfg.borrow_mut();
                c.apply_preset(id);
                let _ = c.save();
            }
            on_apply(false);
        });
        preset_box.append(&btn);
    }
    col.append(&preset_box);

    // Layout
    col.append(&make_section("LAYOUT"));
    let layout_row = GtkBox::new(Orientation::Horizontal, 6);
    let sb_btn = Button::with_label("Arc Sidebar");
    sb_btn.add_css_class("glass-btn");
    sb_btn.set_hexpand(true);
    let tb_btn = Button::with_label("Safari Top Bar");
    tb_btn.add_css_class("glass-btn");
    tb_btn.set_hexpand(true);
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        sb_btn.connect_clicked(move |_| {
            {
                let mut c = cfg.borrow_mut();
                c.layout = "sidebar".to_string();
                let _ = c.save();
            }
            on_apply(true);
        });
    }
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        tb_btn.connect_clicked(move |_| {
            {
                let mut c = cfg.borrow_mut();
                c.layout = "topbar".to_string();
                let _ = c.save();
            }
            on_apply(true);
        });
    }
    layout_row.append(&sb_btn);
    layout_row.append(&tb_btn);
    col.append(&layout_row);

    // Glass appearance sliders
    col.append(&make_section("LIQUID GLASS"));
    let c_snap = config.borrow().clone();

    let (op_row, op_scale) = make_slider_row("Glass Opacity", 0.15, 0.95, 0.01, c_snap.glass_opacity);
    let (rad_row, rad_scale) = make_slider_row("Corner Radius (px)", 6.0, 26.0, 1.0, c_snap.corner_radius as f64);
    let (spec_row, spec_scale) = make_slider_row("Specular Rim", 0.0, 1.0, 0.02, c_snap.specular_intensity);
    let (sw_row, sb_scale) = make_slider_row("Sidebar Width (px)", 180.0, 320.0, 4.0, c_snap.sidebar_width as f64);
    let (zm_row, zm_scale) = make_slider_row("Default Zoom", 0.7, 1.5, 0.05, c_snap.default_zoom);

    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        op_scale.connect_value_changed(move |s| {
            { let mut c = cfg.borrow_mut(); c.glass_opacity = s.value(); let _ = c.save(); }
            on_apply(false);
        });
    }
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        rad_scale.connect_value_changed(move |s| {
            { let mut c = cfg.borrow_mut(); c.corner_radius = s.value().round() as u32; let _ = c.save(); }
            on_apply(false);
        });
    }
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        spec_scale.connect_value_changed(move |s| {
            { let mut c = cfg.borrow_mut(); c.specular_intensity = s.value(); let _ = c.save(); }
            on_apply(false);
        });
    }
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        sb_scale.connect_value_changed(move |s| {
            { let mut c = cfg.borrow_mut(); c.sidebar_width = s.value().round() as i32; let _ = c.save(); }
            on_apply(true);
        });
    }
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        zm_scale.connect_value_changed(move |s| {
            { let mut c = cfg.borrow_mut(); c.default_zoom = s.value(); let _ = c.save(); }
            on_apply(false);
        });
    }

    col.append(&op_row);
    col.append(&rad_row);
    col.append(&spec_row);
    col.append(&sw_row);
    col.append(&zm_row);

    // Accent & Tint hex
    let color_row = GtkBox::new(Orientation::Horizontal, 6);
    let accent_entry = Entry::new();
    accent_entry.add_css_class("glass-omnibar");
    accent_entry.set_text(&c_snap.accent_color);
    accent_entry.set_placeholder_text(Some("#64D2FF"));
    accent_entry.set_hexpand(true);
    let tint_entry = Entry::new();
    tint_entry.add_css_class("glass-omnibar");
    tint_entry.set_text(&c_snap.tint_color);
    tint_entry.set_placeholder_text(Some("#0E1522"));
    tint_entry.set_hexpand(true);
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        accent_entry.connect_activate(move |e| {
            let t = e.text().to_string();
            if t.starts_with('#') && t.len() == 7 {
                { let mut c = cfg.borrow_mut(); c.accent_color = t; let _ = c.save(); }
                on_apply(false);
            }
        });
    }
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        tint_entry.connect_activate(move |e| {
            let t = e.text().to_string();
            if t.starts_with('#') && t.len() == 7 {
                { let mut c = cfg.borrow_mut(); c.tint_color = t; let _ = c.save(); }
                on_apply(false);
            }
        });
    }
    color_row.append(&accent_entry);
    color_row.append(&tint_entry);
    col.append(&color_row);

    // Quick Apple swatches
    let swatches = GtkBox::new(Orientation::Horizontal, 5);
    for (hex, lbl) in [
        ("#64D2FF", "Ice"),
        ("#0071E3", "Blue"),
        ("#BF5AF2", "Iris"),
        ("#30D158", "Mint"),
        ("#FF9F0A", "Amber"),
    ] {
        let b = Button::with_label(lbl);
        b.add_css_class("glass-btn");
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        let ae = accent_entry.clone();
        b.connect_clicked(move |_| {
            ae.set_text(hex);
            { let mut c = cfg.borrow_mut(); c.accent_color = hex.to_string(); let _ = c.save(); }
            on_apply(false);
        });
        swatches.append(&b);
    }
    col.append(&swatches);

    // Performance & Privacy
    col.append(&make_section("PERFORMANCE & PRIVACY"));
    let (sleep_row, sleep_scale) = make_slider_row(
        "Auto-Hibernate Tabs (min, 0=off)",
        0.0,
        60.0,
        1.0,
        c_snap.auto_suspend_minutes as f64,
    );
    {
        let cfg = config.clone();
        sleep_scale.connect_value_changed(move |s| {
            let mut c = cfg.borrow_mut();
            c.auto_suspend_minutes = s.value().round() as u32;
            let _ = c.save();
        });
    }
    col.append(&sleep_row);

    let (ad_row, ad_sw) = make_switch_row("Ad & Tracker Blocker", c_snap.adblock_enabled);
    let (us_row, us_sw) = make_switch_row("UserScripts (.user.js)", c_snap.userscripts_enabled);
    let (fd_row, fd_sw) = make_switch_row("Force Dark Web Pages", c_snap.force_dark_web);
    let (rs_row, rs_sw) = make_switch_row("Restore Session", c_snap.restore_session);
    let (bp_row, bp_sw) = make_switch_row("Block Popups", c_snap.block_popups);
    let (ss_row, ss_sw) = make_switch_row("Smooth Scrolling", c_snap.smooth_scrolling);
    let (hw_row, hw_sw) = make_switch_row("Hardware Acceleration", c_snap.hardware_accel);

    for (sw, field) in [
        (&ad_sw, "adblock"),
        (&us_sw, "userscripts"),
        (&fd_sw, "dark"),
        (&rs_sw, "restore"),
        (&bp_sw, "popups"),
        (&ss_sw, "smooth"),
        (&hw_sw, "hw"),
    ] {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        let field = field.to_string();
        sw.connect_active_notify(move |s| {
            let on = s.is_active();
            {
                let mut c = cfg.borrow_mut();
                match field.as_str() {
                    "adblock" => c.adblock_enabled = on,
                    "userscripts" => c.userscripts_enabled = on,
                    "dark" => c.force_dark_web = on,
                    "restore" => c.restore_session = on,
                    "popups" => c.block_popups = on,
                    "smooth" => c.smooth_scrolling = on,
                    "hw" => c.hardware_accel = on,
                    _ => {}
                }
                let _ = c.save();
            }
            on_apply(false);
        });
    }
    col.append(&ad_row);
    col.append(&us_row);
    col.append(&fd_row);
    col.append(&rs_row);
    col.append(&bp_row);
    col.append(&ss_row);
    col.append(&hw_row);

    // EasyList Filter Management
    col.append(&make_section("EASYLIST & FILTERS"));
    let (has_el, el_count) = easylist_stats();
    let el_status = Label::new(Some(&if has_el {
        format!("EasyList loaded: {el_count} rules")
    } else {
        "EasyList not imported (using built-in rules)".to_string()
    }));
    el_status.add_css_class("muted-label");
    el_status.set_xalign(0.0);

    let el_url_entry = Entry::new();
    el_url_entry.add_css_class("glass-omnibar");
    el_url_entry.set_text(&c_snap.easylist_url);
    el_url_entry.set_placeholder_text(Some("https://easylist.to/easylist/easylist.txt"));
    {
        let cfg = config.clone();
        el_url_entry.connect_changed(move |e| {
            let mut c = cfg.borrow_mut();
            c.easylist_url = e.text().to_string();
            let _ = c.save();
        });
    }

    let el_btns = GtkBox::new(Orientation::Horizontal, 6);
    let el_update_btn = Button::with_label("Update EasyList");
    el_update_btn.add_css_class("glass-btn-accent");
    el_update_btn.set_hexpand(true);
    let el_import_btn = Button::with_label("Import .txt");
    el_import_btn.add_css_class("glass-btn");
    el_btns.append(&el_update_btn);
    el_btns.append(&el_import_btn);

    {
        let cfg = config.clone();
        let status_lbl = el_status.clone();
        let on_adblock = on_reload_adblock.clone();
        let btn = el_update_btn.clone();
        el_update_btn.connect_clicked(move |_| {
            let url = cfg.borrow().easylist_url.trim().to_string();
            if url.is_empty() {
                status_lbl.set_text("Enter an EasyList URL first");
                return;
            }
            btn.set_sensitive(false);
            status_lbl.set_text("Downloading EasyList…");
            let (tx, rx) = mpsc::channel::<Result<usize, String>>();
            std::thread::spawn(move || {
                let res = download_easylist(&url);
                let _ = tx.send(res);
            });
            let status_c = status_lbl.clone();
            let btn_c = btn.clone();
            let on_adblock_c = on_adblock.clone();
            glib::timeout_add_local(Duration::from_millis(120), move || {
                match rx.try_recv() {
                    Ok(Ok(count)) => {
                        status_c.set_text(&format!("Updated: {count} EasyList rules"));
                        btn_c.set_sensitive(true);
                        on_adblock_c();
                        glib::ControlFlow::Break
                    }
                    Ok(Err(err)) => {
                        status_c.set_text(&format!("Error: {err}"));
                        btn_c.set_sensitive(true);
                        glib::ControlFlow::Break
                    }
                    Err(mpsc::TryRecvError::Empty) => glib::ControlFlow::Continue,
                    Err(mpsc::TryRecvError::Disconnected) => {
                        status_c.set_text("Download interrupted");
                        btn_c.set_sensitive(true);
                        glib::ControlFlow::Break
                    }
                }
            });
        });
    }
    {
        let status_lbl = el_status.clone();
        let on_adblock = on_reload_adblock.clone();
        el_import_btn.connect_clicked(move |btn| {
            let dialog = FileDialog::builder()
                .title("Import EasyList Filter (.txt)")
                .build();
            let parent = btn.root().and_then(|r| r.downcast::<gtk4::Window>().ok());
            let status_c = status_lbl.clone();
            let on_adblock_c = on_adblock.clone();
            dialog.open(parent.as_ref(), None::<&gtk4::gio::Cancellable>, move |res| {
                if let Ok(file) = res {
                    if let Some(path) = file.path() {
                        match import_easylist_file(&path) {
                            Ok(count) => {
                                status_c.set_text(&format!("Imported: {count} EasyList rules"));
                                on_adblock_c();
                            }
                            Err(err) => {
                                status_c.set_text(&format!("Import error: {err}"));
                            }
                        }
                    }
                }
            });
        });
    }

    col.append(&el_status);
    col.append(&el_url_entry);
    col.append(&el_btns);

    // UserScripts Management
    col.append(&make_section("USERSCRIPTS (.USER.JS)"));
    let us_status = Label::new(Some("Drop *.user.js files into config/userscripts"));
    us_status.add_css_class("muted-label");
    us_status.set_xalign(0.0);
    let us_btns = GtkBox::new(Orientation::Horizontal, 6);
    let us_open_btn = Button::with_label("Open Folder");
    us_open_btn.add_css_class("glass-btn");
    us_open_btn.set_hexpand(true);
    us_open_btn.connect_clicked(|_| {
        let dir = userscripts_dir();
        let _ = fs::create_dir_all(&dir);
        let _ = std::process::Command::new("xdg-open").arg(dir).spawn();
    });
    let us_reload_btn = Button::with_label("Reload Scripts");
    us_reload_btn.add_css_class("glass-btn-accent");
    {
        let status_c = us_status.clone();
        let on_reload = on_reload_scripts.clone();
        us_reload_btn.connect_clicked(move |_| {
            let count = on_reload();
            status_c.set_text(&format!("Loaded {count} script(s)"));
        });
    }
    us_btns.append(&us_open_btn);
    us_btns.append(&us_reload_btn);
    col.append(&us_status);
    col.append(&us_btns);

    // Search engine
    col.append(&make_section("SEARCH ENGINE"));
    let engines = ["google", "duckduckgo", "startpage", "kagi", "youtube", "custom"];
    let engine_labels = StringList::new(&["Google", "DuckDuckGo", "Startpage", "Kagi", "YouTube", "Custom"]);
    let dd = DropDown::new(Some(engine_labels), None::<gtk4::Expression>);
    let cur_idx = engines.iter().position(|e| *e == c_snap.search_engine).unwrap_or(0) as u32;
    dd.set_selected(cur_idx);
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        dd.connect_selected_notify(move |d| {
            let idx = d.selected() as usize;
            if let Some(eng) = engines.get(idx) {
                { let mut c = cfg.borrow_mut(); c.search_engine = (*eng).to_string(); let _ = c.save(); }
                on_apply(false);
            }
        });
    }
    col.append(&dd);

    // Actions
    col.append(&make_section("POWER & CSS"));
    let suspend_btn = Button::with_label("Hibernate Inactive Tabs Now");
    suspend_btn.add_css_class("glass-btn-accent");
    {
        let on_suspend_now = on_suspend_now.clone();
        suspend_btn.connect_clicked(move |_| on_suspend_now());
    }
    let css_btn = Button::with_label("Edit Chrome CSS (user.css)");
    css_btn.add_css_class("glass-btn");
    css_btn.connect_clicked(|_| open_file_in_editor(&user_css_path()));
    let web_css_btn = Button::with_label("Edit Web CSS (web-user.css)");
    web_css_btn.add_css_class("glass-btn");
    web_css_btn.connect_clicked(|_| open_file_in_editor(&web_user_css_path()));
    let reset_btn = Button::with_label("Reset Defaults");
    reset_btn.add_css_class("glass-btn");
    {
        let cfg = config.clone();
        let on_apply = on_apply.clone();
        reset_btn.connect_clicked(move |_| {
            {
                let mut c = cfg.borrow_mut();
                *c = BrowserConfig::default();
                let _ = c.save();
            }
            on_apply(true);
        });
    }

    col.append(&suspend_btn);
    col.append(&css_btn);
    col.append(&web_css_btn);
    col.append(&reset_btn);

    scroller.set_child(Some(&col));
    drawer.append(&scroller);
    drawer
}
