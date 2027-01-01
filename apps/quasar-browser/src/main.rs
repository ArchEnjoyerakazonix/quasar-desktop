mod adblock;
mod config;
mod newtab;
mod palette;
mod settings_ui;
mod tab;
mod theme;
mod userscripts;
mod window;

use gtk4::gio;
use gtk4::prelude::*;
use gtk4::Application;

fn main() {
    let app = Application::builder()
        .application_id("org.quasar.Browser")
        .flags(gio::ApplicationFlags::HANDLES_OPEN)
        .build();

    app.connect_activate(|application| {
        window::build_browser_window(application, Vec::new());
    });

    app.connect_open(|application, files, _hint| {
        let urls: Vec<String> = files.iter().map(|f| f.uri().to_string()).collect();
        window::build_browser_window(application, urls);
    });

    app.run();
}
