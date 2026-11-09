/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/* CONTENT

Preferences is boring
Everything is in a Handle so user can move the window from anywhere
It is a box, with inside of it a box and an actionbar

the innerbox has widgets for settings.
the actionbar has a donate me and a set back to defaults just like elementaryOS

*/
public class Jorts.PreferenceWindow : Gtk.Window {

    // Ensure only once instance, accessible whenever needed.
    private static PreferenceWindow? instance;
    public static PreferenceWindow get_default () {
        if (instance == null) {
            instance = new PreferenceWindow ();
        }
        return instance;
    }

    private PreferenceWindow () {
        Object (
            title: _("Preferences - Jorts"),
            height_request: 230,
            width_request: 460,
            hide_on_close: true
        );
    }

    construct {
        debug ("Creating preference window");
        Intl.setlocale ();

#if DEVEL
        add_css_class (STYLE_DEVEL);
#endif

        var title_label = new Gtk.Label (_("Preferences for your Jorts"));
        var headerbar = new Gtk.HeaderBar () {
            // TRANSLATORS: Feel free to improvise. The goal is a playful wording to convey the idea of app-wide settings for Jorts
            title_widget = title_label,
            show_title_buttons = false
        };
        headerbar.add_css_class (Granite.STYLE_CLASS_FLAT);

        titlebar = headerbar;

        var prefview = new Jorts.PreferencesView ();
        var handle = new Gtk.WindowHandle () {
            child = prefview
        };

        child = handle;
        set_focus (prefview.close_button);

        close_request.connect_after (on_close);
    }

    private bool on_close () {
        instance = null;
        return false;
    }
}
