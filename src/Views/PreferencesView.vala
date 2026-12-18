/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

 public class Jorts.PreferencesView : Jorts.Box {

    public Gtk.Button close_button;

    Gtk.Switch autostart_toggle;
    Gtk.Button shortcut_button;   // sandbranch
    Jorts.Autostart autostart;

    public PreferencesView () {
        Object (
            orientation: Gtk.Orientation.VERTICAL,
            child_spacing: Jorts.Box.Spacing.SINGLE,
            margin_start: SPACING_DOUBLE,
            margin_end: SPACING_DOUBLE,
            margin_top: SPACING_DOUBLE,
            margin_bottom: SPACING_DOUBLE
        );
    }

    construct {
        // the box with all the settings
        var settingsbox = new Jorts.Box (VERTICAL, SINGLE) {
            valign = Gtk.Align.START,
            vexpand = true
        };

        /***************************************/
        /*               lists                 */
        /***************************************/

        // sandbranch: no list prefix setting, lists are Markdown ("- ")


        /*************************************************/
        /*              scribbly Toggle                  */
        /*************************************************/

        var scribbly_toggle = new Gtk.Switch ();

        Application.settings.bind (KEY_SCRIBBLY,
            scribbly_toggle, "active",
            GLib.SettingsBindFlags.DEFAULT);

        var scribbly_box = new Jorts.SettingsBox (
            _("Scribble unfocused notes (Ctrl+H)"),
            null, //_("You can also use the Ctrl+H shortcut"),
            scribbly_toggle);

        settingsbox.append (scribbly_box);


        /*************************************************/
        /*               hidebar Toggle                  */
        /*************************************************/
        var hidebar_toggle = new Gtk.Switch ();

        Application.settings.bind (KEY_HIDEBAR,
            hidebar_toggle, "active",
            GLib.SettingsBindFlags.DEFAULT);

        var hidebar_box = new Jorts.SettingsBox (
            //TRANSLATORS: Instead of bottom bar you can also use "Action bar" or "button bar"
            _("Hide bottom bar (Ctrl+T)"),
            null, //_("You can also use the Ctrl+T shortcut"),
            hidebar_toggle);

        settingsbox.append (hidebar_box);

        // sandbranch: format as you type
        var autoformat_toggle = new Gtk.Switch ();
        Application.settings.bind (KEY_AUTOFORMAT, autoformat_toggle, "active", GLib.SettingsBindFlags.DEFAULT);
        settingsbox.append (new Jorts.SettingsBox (
            _("Format as you type"),
            _("\"* \" starts a list, \"[] \" a checkbox; Enter continues lists"),
            autoformat_toggle));

        // sandbranch: how many recent notes the tray menu lists
        var recent_spin = new Gtk.SpinButton.with_range (3, 30, 1);
        Application.settings.bind (KEY_TRAY_RECENT, recent_spin, "value", GLib.SettingsBindFlags.DEFAULT);
        settingsbox.append (new Jorts.SettingsBox (
            _("Recent notes in the tray"),
            _("Newest first; every note is under All notes"),
            recent_spin));

        // sandbranch: spell checking
        var spell_toggle = new Gtk.Switch ();
        Application.settings.bind (KEY_SPELLCHECK, spell_toggle, "active", GLib.SettingsBindFlags.DEFAULT);
        settingsbox.append (new Jorts.SettingsBox (
            _("Check spelling"),
            _("Right-click a word for suggestions and the language"),
            spell_toggle));

        // sandbranch: a desktop-wide key to show or hide all notes (GlobalShortcuts portal)
        shortcut_button = new Gtk.Button ();
        var shortcut_box = new Jorts.SettingsBox (
            _("Show or hide all notes from anywhere"),
            null,
            shortcut_button);
        shortcut_button.clicked.connect (() => Application.shortcut.choose.begin ());
        Application.shortcut.notify["trigger"].connect (update_shortcut);
        Application.shortcut.notify["available"].connect (update_shortcut);
        update_shortcut ();
        settingsbox.append (shortcut_box);



        /***********************************************/
        /*      sandbranch: Nextcloud Notes sync       */
        /***********************************************/
        settingsbox.append (nextcloud_section ());


        /***********************************************/
        /*               Restore_last                  */
        /***********************************************/

        //TRANSLATORS: Button to restore sticky notes the application
        var restore_button = new Gtk.Button () {
            label = _("Restore note"),
            tooltip_markup = Jorts.markup_accel_tooltip (
                {"<Ctrl>R"},
                _("Restore the last deleted sticky note")
            ),
            action_name = Application.ACTION_PREFIX + Application.ACTION_RESTORE_LAST,
            width_request = 96,
        };


            /****************************************************/
            /*               Autostart Request                  */
            /****************************************************/

            autostart_toggle = new Gtk.Switch ();

            Application.settings.bind (KEY_AUTOSTART,
                autostart_toggle, "active",
                GLib.SettingsBindFlags.DEFAULT);

            autostart = new Jorts.Autostart ();
            autostart_toggle.active = Jorts.Autostart.is_set ();
            autostart_toggle.notify["state"].connect (handle_toggle_autostart);
            //autostart.fail.connect (toast.)

            var autostart_box = new Jorts.SettingsBox (
                _("Start on log in"),
                null,
                autostart_toggle);

            settingsbox.append (autostart_box);

        /*************************************************/
        // Bar at the bottom
        var actionbar = new Jorts.Box (HORIZONTAL, HALF) {
            valign = Gtk.Align.END,
            margin_top = SPACING_STANDARD,
            hexpand = true,
            vexpand = false
        };

        // sandbranch: no Close button here, the title bar has an X
        var right_box = new Jorts.Box (HORIZONTAL, HALF) {
            halign = Gtk.Align.END,
            hexpand = true
        };
        right_box.append (restore_button);

        actionbar.append (right_box);

        append (settingsbox);
        append (actionbar);
    }

    private void handle_toggle_autostart () {
        autostart.set_enabled (autostart_toggle.active);
    }

    /**
     * sandbranch: the Nextcloud account. The app password goes to the keyring, the rest to
     * settings. Connect checks the login and the Notes app, then syncs.
     */
    private Gtk.Widget nextcloud_section () {
        var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 6) {margin_top = 12};

        var heading = new Gtk.Label (_("Sync with Nextcloud Notes")) {xalign = 0};
        heading.add_css_class ("heading");
        box.append (heading);

        var explain = new Gtk.Label (_("The notes in one category of Nextcloud Notes are your sticky notes. Colours, sizes and positions stay on this computer. Create an app password in Nextcloud under Settings, Security.")) {
            xalign = 0, wrap = true, max_width_chars = 50
        };
        explain.add_css_class ("dim-label");
        box.append (explain);

        var grid = new Gtk.Grid () {row_spacing = 6, column_spacing = 12, margin_top = 6};
        var server = new Gtk.Entry () {hexpand = true, placeholder_text = "https://cloud.example.com"};
        var user = new Gtk.Entry () {hexpand = true};
        var password = new Gtk.PasswordEntry () {hexpand = true, show_peek_icon = true};
        var category = new Gtk.Entry () {hexpand = true};
        server.text = Application.settings.get_string (NextcloudSync.KEY_SERVER);
        user.text = Application.settings.get_string (NextcloudSync.KEY_USER);
        category.text = NextcloudSync.category ();
        if (NextcloudSync.password () != null) {
            password.placeholder_text = _("(saved in the keyring)");
        }

        string[] labels = {_("Server"), _("User"), _("App password"), _("Category")};
        Gtk.Widget[] fields = {server, user, password, category};
        for (int i = 0; i < labels.length; i++) {
            grid.attach (new Gtk.Label (labels[i]) {xalign = 1}, 0, i);
            grid.attach (fields[i], 1, i);
        }
        box.append (grid);

        var status = new Gtk.Label ("") {xalign = 0, wrap = true, max_width_chars = 50};
        status.add_css_class ("dim-label");
        var connect = new Gtk.Button.with_label (_("Connect")) {halign = Gtk.Align.END};
        connect.add_css_class ("suggested-action");
        var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
        status.hexpand = true;
        row.append (status);
        row.append (connect);
        box.append (row);

        connect.clicked.connect (() => {
            Application.settings.set_string (NextcloudSync.KEY_SERVER, server.text.strip ());
            Application.settings.set_string (NextcloudSync.KEY_USER, user.text.strip ());
            Application.settings.set_string (NextcloudSync.KEY_CATEGORY, category.text.strip ());
            if (password.text != "") {
                try {
                    NextcloudSync.store_password (password.text);
                    password.text = "";
                    password.placeholder_text = _("(saved in the keyring)");
                } catch (Error e) {
                    status.label = _("Could not save the app password in the keyring: %s").printf (e.message);
                    return;
                }
            }
            status.label = _("Connecting…");
            connect.sensitive = false;
            Application.sync.test_connection.begin ((obj, res) => {
                var problem = Application.sync.test_connection.end (res);
                connect.sensitive = true;
                if (problem == null) {
                    status.label = _("Connected. Notes in \"%s\" are synced.").printf (NextcloudSync.category ());
                    Application.sync.sync_now ();
                } else {
                    status.label = problem;
                }
            });
        });

        return box;
    }

    // sandbranch
    private void update_shortcut () {
        var sc = Application.shortcut;
        shortcut_button.label = sc.trigger ?? _("Set shortcut…");
        shortcut_button.sensitive = sc.available;
        shortcut_button.tooltip_text = sc.available
            ? _("Choose the key; your desktop asks for it")
            : _("Your desktop does not offer this. Make a custom keyboard shortcut that runs: fastis --toggle");
    }
}
