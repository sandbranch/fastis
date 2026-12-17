/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: note positions, over D-Bus, for the jorts-positions GNOME Shell extension.
 *
 * On Wayland an app cannot read or set where its windows are; only the compositor can.
 * The extension reports where each note window is moved to (SetPosition) and asks where
 * a note window belongs when it appears (GetPosition). Windows are named by their
 * GtkApplicationWindow object path, which the shell knows as gtk_window_object_path.
 * The position itself is stored with the note in saved_state.json.
 */
[DBus (name = "page.codeberg.elly_code.jorts.Positions")]
public class Jorts.Positions : Object {

    public const string PATH_SUFFIX = "/Positions";

    private StickyNoteWindow? find (string window_path) {
        unowned var app = (Gtk.Application) GLib.Application.get_default ();
        var base_path = app.get_dbus_object_path () + "/window/";
        foreach (unowned var note in Application.note_manager.open_notes) {
            if (base_path + note.get_id ().to_string () == window_path) {
                return note;
            }
        }
        return null;
    }

    /**
     * Where the note in this window was last seen. known is false for a new note or a
     * window that is not a note (preferences).
     */
    public void get_position (string window_path, out bool known, out int x, out int y) throws DBusError, IOError {
        var note = find (window_path);
        known = note != null && note.pos_x >= 0 && note.pos_y >= 0;
        x = note != null ? note.pos_x : -1;
        y = note != null ? note.pos_y : -1;
    }

    public void set_position (string window_path, int x, int y) throws DBusError, IOError {
        var note = find (window_path);
        if (note == null || (note.pos_x == x && note.pos_y == y)) {return;}
        note.pos_x = x;
        note.pos_y = y;
        Application.note_manager.save_all ();
    }

    /**
     * Lets the extension tell its own windows apart from other apps' cheaply
     */
    public string app_id { owned get {return APP_ID;} }
}
