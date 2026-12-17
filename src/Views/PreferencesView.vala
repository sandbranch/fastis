/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

 public class Jorts.PreferencesView : Jorts.Box {

    public Gtk.Button close_button;

    Gtk.Switch autostart_toggle;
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

        var list_dropdown = new Gtk.DropDown.from_strings (ListPrefix.all_dropdown ()) {
            halign = Gtk.Align.END,
            hexpand = false,
            valign = Gtk.Align.CENTER
        };

        list_dropdown.selected = Application.settings.get_enum (KEY_LIST);
        list_dropdown.notify["selected"].connect (() => {
            Application.settings.set_enum (KEY_LIST, (int)list_dropdown.selected);
        });

        var lists_box = new SettingsBox (
            _("List item prefix"),
            null, //_("If disabled, the toggle list button will be hidden"),
            list_dropdown);

        settingsbox.append (lists_box);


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
                _("Show notes on log in"),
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

        var close = new Gtk.Button () {
            action_name = "window.close",
            width_request = 96,
            label = _("Close"),
            tooltip_markup = Jorts.markup_accel_tooltip (
                {"<Alt>F4"},
                _("Close preferences")
            )
        };

        var right_box = new Jorts.Box (HORIZONTAL, HALF) {
            halign = Gtk.Align.END,
            hexpand = true
        };
        right_box.append (restore_button);
        right_box.append (close);

        actionbar.append (right_box);

        append (settingsbox);
        append (actionbar);
    }

    private void handle_toggle_autostart () {
        autostart.set_enabled (autostart_toggle.active);
    }
}
