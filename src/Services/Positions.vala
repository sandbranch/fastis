/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: note positions, over D-Bus, for the fastis-positions GNOME Shell extension.
 *
 * On Wayland an app cannot read or set where its windows are; only the compositor can.
 * The extension reports where each note window is moved to (SetPosition) and asks where
 * a note window belongs when it appears (GetPosition). Windows are named by their
 * GtkApplicationWindow object path, which the shell knows as gtk_window_object_path.
 * The position itself is stored with the note in state.json. The extension also keeps
 * pinned notes on top and on every workspace (GetPinned, PinnedChanged).
 */
[DBus (name = "io.github.sandbranch.Fastis.Positions")]
public class Jorts.Positions : Object {

    public const string PATH_SUFFIX = "/Positions";

    private StickyNoteWindow? find (string window_path) {
        foreach (unowned var note in Application.note_manager.open_notes) {
            if (path_of (note) == window_path) {
                return note;
            }
        }
        return null;
    }

    /**
     * A window's D-Bus object path, which the shell knows as gtk_window_object_path
     */
    public static string path_of (Gtk.ApplicationWindow window) {
        unowned var app = (Gtk.Application) GLib.Application.get_default ();
        return app.get_dbus_object_path () + "/window/" + window.get_id ().to_string ();
    }

    /**
     * Whether the fastis-positions extension is running in GNOME Shell: positions and
     * pinning need it
     */
    public static async bool extension_active () {
        try {
            var bus = yield Bus.get (BusType.SESSION);
            var reply = yield bus.call ("org.gnome.Shell.Extensions", "/org/gnome/Shell/Extensions",
                "org.gnome.Shell.Extensions", "GetExtensionInfo",
                new Variant ("(s)", EXTENSION_UUID), new VariantType ("(a{sv})"),
                DBusCallFlags.NONE, 1000, null);
            var state = reply.get_child_value (0).lookup_value ("state", VariantType.DOUBLE);
            return state != null && state.get_double () == 1.0;   // 1: active
        } catch (Error e) {
            return false;   // not GNOME Shell
        }
    }

    public const string EXTENSION_UUID = "fastis-positions@sandbranch.github.io";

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
     * sandbranch: whether the note in this window is pinned: kept above other windows and
     * on every workspace, which only the shell can do
     */
    public bool get_pinned (string window_path) throws DBusError, IOError {
        var note = find (window_path);
        return note != null && note.note_pinned;
    }

    /**
     * A note was pinned or unpinned
     */
    public signal void pinned_changed (string window_path, bool pinned);

    /**
     * Lets the extension tell its own windows apart from other apps' cheaply
     */
    public string app_id { owned get {return APP_ID;} }
}
