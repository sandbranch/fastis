/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: reminder choices, folded out in a note's menu by its alarm clock button.
 * Quick choices (in an hour, this evening, tomorrow morning) or a day of the coming week
 * and a time. At that time the note comes up with a desktop notification. Reminders stay
 * on this computer; Nextcloud Notes has no place for them.
 */
public class Jorts.ReminderBox : Gtk.Box {

    const int DAYS = 7;

    private Gtk.Button evening;
    private Gtk.Button clear;
    private Gtk.DropDown day;
    private Gtk.Entry time;

    construct {
        orientation = Gtk.Orientation.VERTICAL;
        spacing = 2;
        margin_top = 4;
        margin_bottom = 4;

        var in_hour = choice (_("In an hour"));
        in_hour.clicked.connect (() => remind (new DateTime.now_local ().add_hours (1).to_unix ()));
        append (in_hour);

        evening = choice (_("This evening, 18:00"));
        evening.clicked.connect (() => remind (day_at (0, 18, 0).to_unix ()));
        append (evening);

        var morning = choice (_("Tomorrow morning, 09:00"));
        morning.clicked.connect (() => remind (day_at (1, 9, 0).to_unix ()));
        append (morning);

        // A day of the coming week and a time
        var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 4) {margin_top = 4};
        day = new Gtk.DropDown.from_strings (day_names ()) {hexpand = true};
        time = new Gtk.Entry () {
            width_chars = 5,
            max_width_chars = 5,
            xalign = 0.5f,
            placeholder_text = "14:30",
            input_purpose = Gtk.InputPurpose.DIGITS
        };
        time.changed.connect (() => time.remove_css_class ("error"));
        var set_button = new Gtk.Button.with_label (_("Remind me")) {
            tooltip_text = _("Remind me on this day at this time")
        };
        set_button.add_css_class ("suggested-action");
        set_button.clicked.connect (on_set);
        time.activate.connect (on_set);
        row.append (day);
        row.append (time);
        row.append (set_button);
        append (row);

        clear = choice (_("No reminder"));
        clear.clicked.connect (() => remind (0));
        append (clear);

        map.connect (refresh);
    }

    private Gtk.Button choice (string label) {
        var b = new Gtk.Button.with_label (label) {has_frame = false};
        ((Gtk.Label) b.child).xalign = 0;
        return b;
    }

    /**
     * "Today", "Tomorrow", then "Saturday 20 Dec" and so on
     */
    private static string[] day_names () {
        string[] names = {_("Today"), _("Tomorrow")};
        var now = new DateTime.now_local ();
        for (var i = 2; i < DAYS; i++) {
            names += now.add_days (i).format ("%A %e %b").replace ("  ", " ");
        }
        return names;
    }

    private static DateTime day_at (int days_ahead, int h, int m) {
        var d = new DateTime.now_local ().add_days (days_ahead);
        return new DateTime.local (d.get_year (), d.get_month (), d.get_day_of_month (), h, m, 0);
    }

    /**
     * "14:30", "14.30", "1430" or "14"; false if it is not a time
     */
    public static bool parse_time (string text, out int h, out int m) {
        h = m = 0;
        var t = text.strip ().replace (".", ":");
        if (!(":" in t) && t.length > 2) {t = t.substring (0, t.length - 2) + ":" + t.substring (t.length - 2);}
        var parts = t.split (":");
        if (parts.length < 1 || parts.length > 2) {return false;}
        foreach (var p in parts) {
            if (p == "" || p.length > 2) {return false;}
            for (var i = 0; i < p.length; i++) {
                if (!p[i].isdigit ()) {return false;}
            }
        }
        h = int.parse (parts[0]);
        m = parts.length == 2 ? int.parse (parts[1]) : 0;
        return h < 24 && m < 60;
    }

    private void on_set () {
        int h, m;
        if (!parse_time (time.text, out h, out m)) {
            time.add_css_class ("error");
            time.grab_focus ();
            return;
        }
        remind (day_at ((int) day.selected, h, m).to_unix ());
    }

    /**
     * Fills in the current reminder, or a suggestion an hour from now
     */
    public void refresh () {
        var now = new DateTime.now_local ();
        evening.visible = now.get_hour () < 17;
        var note = get_ancestor (typeof (StickyNoteWindow)) as StickyNoteWindow;
        var at = note != null ? note.note_remind_at : 0;
        clear.visible = at > 0;
        var shown = at > 0 ? new DateTime.from_unix_local (at) : now.add_hours (1);
        var today = day_at (0, 0, 0);
        var ahead = (int) ((shown.to_unix () - today.to_unix ()) / 86400);
        day.selected = (uint) ahead.clamp (0, DAYS - 1);
        time.text = shown.format ("%H:%M");
        time.remove_css_class ("error");
    }

    private void remind (int64 at) {
        var menu = get_ancestor (typeof (Gtk.Popover)) as Gtk.Popover;
        if (menu != null) {menu.popdown ();}
        activate_action (StickyNoteWindow.ACTION_PREFIX + StickyNoteWindow.ACTION_REMIND, "x", at);
    }
}
