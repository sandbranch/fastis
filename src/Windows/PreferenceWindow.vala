/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

public class Jorts.PreferenceWindow : Gtk.Window {

    public PreferenceWindow (Jorts.Application app) {
        Object (
            title: _("Preferences - Jorts"),
            application: (Gtk.Application)app,
            height_request: 270,
            width_request: 480,
            resizable: false,
            hide_on_close: true
        );
    }

    construct {
        debug ("Creating preference window");
        Intl.setlocale ();

#if DEVEL
        add_css_class (STYLE_DEVEL);
#endif
        
        // TRANSLATORS: Feel free to improvise. The goal is a playful wording to convey the idea of app-wide settings for Jorts
        var title_label = new Gtk.Label ("<b>%s</b>".printf (_("Preferences for your Jorts"))) {
            use_markup = true
        };

        titlebar = new Gtk.HeaderBar () {
            title_widget = title_label,
            show_title_buttons = false
        };
        titlebar.add_css_class (Granite.STYLE_CLASS_FLAT);

        child = new Gtk.WindowHandle () {
            child = new Jorts.PreferencesView ()
        };

        hide ();
    }
}
