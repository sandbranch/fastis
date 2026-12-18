/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: a tray icon for Jorts.
 *
 * Speaks StatusNotifierItem plus com.canonical.dbusmenu directly over GDBus, so it needs
 * no extra library and no GTK3. That is what the GNOME AppIndicator extension, KDE, Xfce,
 * MATE and Budgie read. (libayatana-appindicator-glib exports its menu as org.gtk.Menus
 * instead, which the GNOME extension does not show.)
 *
 * Menu: show all, hide all, new note, the most recent notes without a group, newest first
 * (a check mark on the ones that are showing; choosing one shows or hides it), a submenu per
 * group (show or hide the group, then its notes), All notes (a submenu, which GNOME Shell
 * scrolls when the menu fills the screen; the menu itself never scrolls), Recently deleted
 * (choosing one brings it back), sync status, preferences, quit. A left click (Activate)
 * toggles all notes.
 */
public class Jorts.TrayIcon : Object {

    const string ITEM_PATH = "/StatusNotifierItem";
    const string MENU_PATH = "/MenuBar";
    const string WATCHER = "org.kde.StatusNotifierWatcher";
    const int DELETED_MAX = 8;

    private Jorts.TrayItem item;
    private Jorts.TrayMenu menu;
    private DBusConnection connection;
    private string bus_name;
    private uint rebuild_id = 0;

    public TrayIcon (DBusConnection connection) {
        this.connection = connection;
        item = new TrayItem ();
        menu = new TrayMenu ();
        bus_name = "org.kde.StatusNotifierItem-%d-1".printf ((int) Posix.getpid ());

        item.activated.connect (toggle_all);
        menu.clicked.connect (on_clicked);

        try {
            connection.register_object (ITEM_PATH, item);
            connection.register_object (MENU_PATH, menu);
        } catch (IOError e) {
            warning ("Tray icon: cannot export on D-Bus: %s", e.message);
            return;
        }

        Bus.own_name_on_connection (connection, bus_name, BusNameOwnerFlags.NONE);
        Bus.watch_name_on_connection (connection, WATCHER, BusNameWatcherFlags.NONE, register_with_watcher);

        Application.note_manager.notes_changed.connect (queue_rebuild);
        Application.settings.changed[KEY_TRAY_RECENT].connect (queue_rebuild);
        if (Application.sync != null) {
            Application.sync.status_changed.connect (queue_rebuild);
        }
        rebuild ();
    }

    private void register_with_watcher () {
        connection.call.begin (
            WATCHER, "/StatusNotifierWatcher", WATCHER, "RegisterStatusNotifierItem",
            new Variant ("(s)", bus_name), null, DBusCallFlags.NONE, -1, null,
            (obj, res) => {
                try {
                    connection.call.end (res);
                } catch (Error e) {
                    warning ("Tray icon: watcher refused us: %s", e.message);
                }
            });
    }

    private void toggle_all () {
        Application.note_manager.toggle_all ();
    }

    private void queue_rebuild () {
        if (rebuild_id != 0) {return;}
        rebuild_id = Idle.add (() => {
            rebuild_id = 0;
            rebuild ();
            return Source.REMOVE;
        });
    }

    private void rebuild () {
        var manager = Application.note_manager;
        var entries = new Gee.ArrayList<TrayMenu.Entry> ();
        bool any = manager.open_notes.size > 0;

        entries.add (new TrayMenu.Entry.action (TrayMenu.ID_SHOW_ALL, _("Show all notes"), any));
        entries.add (new TrayMenu.Entry.action (TrayMenu.ID_HIDE_ALL, _("Hide all notes"), manager.visible_count () > 0));
        entries.add (new TrayMenu.Entry.action (TrayMenu.ID_NEW, _("New note"), true));
        entries.add (new TrayMenu.Entry.action (TrayMenu.ID_NEW_CLIPBOARD, _("New note from clipboard"), true));

        // Ids for the entries made here, which change with every rebuild
        int next_id = TrayMenu.ID_DYNAMIC;
        var all = manager.recent (int.MAX);

        // The most recent notes without a group
        var loose = new Gee.ArrayList<unowned StickyNoteWindow> ();
        foreach (unowned var note in all) {
            if (note.note_group == "") {loose.add (note);}
        }
        int limit = Application.settings.get_int (KEY_TRAY_RECENT);
        var groups = manager.groups ();
        if (loose.size > 0 || groups.size > 0) {
            entries.add (new TrayMenu.Entry.separator (TrayMenu.ID_SEP1));
        }
        for (int i = 0; i < loose.size && i < limit; i++) {
            entries.add (note_entry (next_id++, loose[i]));
        }

        // A submenu per group: show or hide it all, then its notes, newest first
        foreach (var group in groups) {
            var sub = new TrayMenu.Entry.action (next_id++, group.replace ("_", "__"), true);
            sub.children = new Gee.ArrayList<TrayMenu.Entry> ();
            var show = new TrayMenu.Entry.action (next_id++, _("Show all in group"), true);
            show.group = group; show.group_show = true;
            var hide = new TrayMenu.Entry.action (next_id++, _("Hide all in group"), true);
            hide.group = group; hide.group_show = false;
            sub.children.add (show);
            sub.children.add (hide);
            sub.children.add (new TrayMenu.Entry.separator (next_id++));
            foreach (unowned var note in all) {
                if (note.note_group == group) {sub.children.add (note_entry (next_id++, note));}
            }
            entries.add (sub);
        }

        // Every note, newest first, as soon as some note is not listed at the top
        if (all.size > int.min (loose.size, limit)) {
            var sub = new TrayMenu.Entry.action (next_id++, _("All notes"), true);
            sub.children = new Gee.ArrayList<TrayMenu.Entry> ();
            foreach (unowned var note in all) {
                sub.children.add (note_entry (next_id++, note));
            }
            entries.add (sub);
        }

        // Deleted notes, to bring back
        var deleted = manager.recently_deleted (DELETED_MAX);
        if (deleted.size > 0) {
            var sub = new TrayMenu.Entry.action (TrayMenu.ID_DELETED, _("Recently deleted"), true);
            sub.children = new Gee.ArrayList<TrayMenu.Entry> ();
            int id = next_id;
            foreach (var d in deleted) {
                var title = StickyNoteWindow.label_for (d.data.title, d.data.content);
                var label = "%s   %s".printf (title, when (d.deleted_at)).replace ("_", "__");
                var entry = new TrayMenu.Entry.action (id++, label, true);
                entry.deleted_id = d.data.id;
                sub.children.add (entry);
            }
            entries.add (new TrayMenu.Entry.separator (TrayMenu.ID_SEP4));
            entries.add (sub);
        }

        entries.add (new TrayMenu.Entry.separator (TrayMenu.ID_SEP2));

        // Options: Nextcloud sync status and preferences
        var sync = Application.sync;
        if (sync != null && sync.configured ()) {
            entries.add (new TrayMenu.Entry.action (TrayMenu.ID_SYNC_STATUS, sync_status (sync), false));
            entries.add (new TrayMenu.Entry.action (TrayMenu.ID_SYNC_NOW, _("Sync now"), !sync.busy));
        }
        entries.add (new TrayMenu.Entry.action (TrayMenu.ID_PREFERENCES, _("Preferences…"), true));
        entries.add (new TrayMenu.Entry.separator (TrayMenu.ID_SEP3));
        entries.add (new TrayMenu.Entry.action (TrayMenu.ID_QUIT, _("Quit"), true));

        menu.set_entries (entries);
    }

    private static TrayMenu.Entry note_entry (int id, StickyNoteWindow note) {
        // dbusmenu labels use _ as the mnemonic marker
        return new TrayMenu.Entry.for_note (id, note.menu_label ().replace ("_", "__"), note.visible, note);
    }

    /**
     * When a note was deleted: the time today, otherwise the date
     */
    private static string when (int64 time) {
        if (time <= 0) {return "";}
        var then = new DateTime.from_unix_local (time);
        var now = new DateTime.now_local ();
        if (then.get_year () == now.get_year () && then.get_day_of_year () == now.get_day_of_year ()) {
            return then.format ("%H:%M");
        }
        return then.format ("%e %b").strip ();
    }

    private static string sync_status (NextcloudSync sync) {
        if (sync.busy) {return _("Syncing with Nextcloud…");}
        if (sync.last_error != null) {return _("Not synced: %s").printf (sync.last_error);}
        if (sync.last_sync == 0) {return _("Not synced yet");}
        var time = new DateTime.from_unix_local (sync.last_sync);
        return _("Synced with Nextcloud at %s").printf (time.format ("%H:%M"));
    }

    private void on_clicked (TrayMenu.Entry entry) {
        var manager = Application.note_manager;
        unowned var app = GLib.Application.get_default ();

        switch (entry.id) {
            case TrayMenu.ID_SHOW_ALL: manager.show_all (); break;
            case TrayMenu.ID_HIDE_ALL: manager.hide_all (); break;
            case TrayMenu.ID_NEW: manager.new_note (); break;
            case TrayMenu.ID_NEW_CLIPBOARD: manager.new_note_from_clipboard (); break;
            case TrayMenu.ID_QUIT: app.activate_action (Application.ACTION_QUIT, null); break;
            case TrayMenu.ID_SYNC_NOW: Application.sync.sync_now (); break;
            case TrayMenu.ID_PREFERENCES: app.activate_action (Application.ACTION_SHOW_PREFERENCES, null); break;
            default:
                if (entry.deleted_id != null) {
                    manager.restore_deleted (entry.deleted_id);
                    break;
                }
                if (entry.group != null) {
                    if (entry.group_show) {
                        manager.show_group (entry.group);
                    } else {
                        manager.hide_group (entry.group);
                    }
                    break;
                }
                // The note may have been deleted since the menu was built. A ticked
                // (showing) note is hidden, the way its tick suggests.
                if (entry.note != null && manager.open_notes.contains (entry.note)) {
                    if (entry.note.visible) {
                        manager.hide_note (entry.note);
                    } else {
                        manager.show_note (entry.note);
                    }
                }
                break;
        }
    }
}


/**
 * org.kde.StatusNotifierItem
 */
[DBus (name = "org.kde.StatusNotifierItem")]
public class Jorts.TrayItem : Object {

    [DBus (visible = false)]
    public signal void activated ();

    public string category { owned get {return "ApplicationStatus";} }
    public string id { owned get {return APP_ID;} }
    public string title { owned get {return NICENAME;} }
    public string status { owned get {return "Active";} }
    public int window_id { get {return 0;} }
    public string icon_name { owned get {return APP_ID + "-symbolic";} }
    public string icon_theme_path { owned get {return own_icon_dir ();} }

    /**
     * <prefix>/share/icons next to our executable, so the panel finds the symbol even when
     * Jorts runs from somewhere other than /usr (a preview, a local build)
     */
    private static string own_icon_dir () {
        try {
            var exe = FileUtils.read_link ("/proc/self/exe");
            var dir = Path.build_filename (Path.get_dirname (Path.get_dirname (exe)), "share", "icons");
            if (FileUtils.test (dir, FileTest.IS_DIR)) {return dir;}
        } catch (FileError e) {}
        return "";
    }
    public string overlay_icon_name { owned get {return "";} }
    public string attention_icon_name { owned get {return "";} }
    public bool item_is_menu { get {return false;} }
    public ObjectPath menu { owned get {return new ObjectPath ("/MenuBar");} }

    public void activate (int x, int y) throws DBusError, IOError {
        activated ();
    }

    public void secondary_activate (int x, int y) throws DBusError, IOError {
        activated ();
    }

    public void context_menu (int x, int y) throws DBusError, IOError {}

    public void scroll (int delta, string orientation) throws DBusError, IOError {}

    public signal void new_title ();
    public signal void new_icon ();
    public signal void new_attention_icon ();
    public signal void new_overlay_icon ();
    public signal void new_tool_tip ();
    public signal void new_status (string status);
}


/**
 * com.canonical.dbusmenu: a menu under root item 0, with submenus
 */
[DBus (name = "com.canonical.dbusmenu")]
public class Jorts.TrayMenu : Object {

    public const int ID_SHOW_ALL = 1;
    public const int ID_HIDE_ALL = 2;
    public const int ID_NEW = 3;
    public const int ID_SEP1 = 4;
    public const int ID_SEP2 = 5;
    public const int ID_QUIT = 6;
    public const int ID_SYNC_STATUS = 7;
    public const int ID_SYNC_NOW = 8;
    public const int ID_PREFERENCES = 9;
    public const int ID_SEP3 = 10;
    public const int ID_DELETED = 11;
    public const int ID_SEP4 = 12;
    public const int ID_NEW_CLIPBOARD = 13;
    public const int ID_DYNAMIC = 100;    // notes, groups, deleted notes: numbered per rebuild

    public class Entry : Object {
        public int id;
        public string label;
        public bool enabled = true;
        public bool is_separator = false;
        public bool is_note = false;
        public bool checked = false;
        public unowned StickyNoteWindow? note = null;
        public string? deleted_id = null;              // a note in Recently deleted
        public string? group = null;                   // show or hide this group
        public bool group_show = false;
        public Gee.ArrayList<Entry>? children = null;  // a submenu

        public Entry.action (int id, string label, bool enabled) {
            this.id = id; this.label = label; this.enabled = enabled;
        }

        public Entry.separator (int id) {
            this.id = id; this.label = ""; this.is_separator = true;
        }

        public Entry.for_note (int id, string label, bool checked, StickyNoteWindow note) {
            this.id = id; this.label = label; this.is_note = true; this.checked = checked; this.note = note;
        }

        public Variant props () {
            var b = new VariantBuilder (new VariantType ("a{sv}"));
            if (is_separator) {
                b.add ("{sv}", "type", new Variant.string ("separator"));
            } else {
                b.add ("{sv}", "label", new Variant.string (label));
                b.add ("{sv}", "enabled", new Variant.boolean (enabled));
            }
            if (children != null) {
                b.add ("{sv}", "children-display", new Variant.string ("submenu"));
            }
            if (is_note) {
                b.add ("{sv}", "toggle-type", new Variant.string ("checkmark"));
                b.add ("{sv}", "toggle-state", new Variant.int32 (checked ? 1 : 0));
            }
            return b.end ();
        }
    }

    [DBus (visible = false)]
    public signal void clicked (Entry entry);

    private Gee.ArrayList<Entry> entries = new Gee.ArrayList<Entry> ();
    private uint revision = 1;

    [DBus (visible = false)]
    public void set_entries (Gee.ArrayList<Entry> new_entries) {
        entries = new_entries;
        revision++;
        layout_updated (revision, 0);
    }

    private Variant node (int id, Variant props, Variant[] children) {
        return new Variant.tuple ({
            new Variant.int32 (id),
            props,
            new Variant.array (VariantType.VARIANT, children)
        });
    }

    private Variant root () {
        var b = new VariantBuilder (new VariantType ("a{sv}"));
        b.add ("{sv}", "children-display", new Variant.string ("submenu"));
        return node (0, b.end (), child_nodes (entries));
    }

    private Variant[] child_nodes (Gee.ArrayList<Entry>? list) {
        Variant[] children = {};
        if (list == null) {return children;}
        foreach (var e in list) {
            children += new Variant.variant (node (e.id, e.props (), child_nodes (e.children)));
        }
        return children;
    }

    private Entry? find (int id) {
        return find_in (entries, id);
    }

    private Entry? find_in (Gee.ArrayList<Entry>? list, int id) {
        if (list == null) {return null;}
        foreach (var e in list) {
            if (e.id == id) {return e;}
            var inner = find_in (e.children, id);
            if (inner != null) {return inner;}
        }
        return null;
    }

    public void get_layout (int parent_id, int recursion_depth, string[] property_names,
                            out uint revision, [DBus (signature = "(ia{sv}av)")] out Variant layout)
                            throws DBusError, IOError {
        revision = this.revision;
        if (parent_id == 0) {
            layout = root ();
            return;
        }
        var e = find (parent_id);
        var props = e != null ? e.props () : new Variant.array (new VariantType ("{sv}"), {});
        layout = node (parent_id, props, e != null ? child_nodes (e.children) : new Variant[] {});
    }

    public void get_group_properties (int[] ids, string[] property_names,
                                      [DBus (signature = "a(ia{sv})")] out Variant properties)
                                      throws DBusError, IOError {
        var b = new VariantBuilder (new VariantType ("a(ia{sv})"));
        foreach (var id in ids) {
            var e = find (id);
            if (e != null) {
                b.add_value (new Variant.tuple ({new Variant.int32 (id), e.props ()}));
            }
        }
        properties = b.end ();
    }

    [DBus (name = "GetProperty")]
    public Variant get_item_property (int id, string name) throws DBusError, IOError {
        var e = find (id);
        if (e != null) {
            var v = e.props ().lookup_value (name, null);
            if (v != null) {return v;}
        }
        return new Variant.string ("");
    }

    public void event (int id, string event_id, Variant data, uint timestamp) throws DBusError, IOError {
        if (event_id != "clicked") {return;}
        var e = find (id);
        if (e != null && !e.is_separator && e.enabled) {
            // Leave the D-Bus call before windows change
            Idle.add (() => {clicked (e); return Source.REMOVE;});
        }
    }

    public int[] event_group ([DBus (signature = "a(isvu)")] Variant events) throws DBusError, IOError {
        foreach (var ev in events) {
            int id; string event_id; Variant data; uint timestamp;
            ev.get ("(isvu)", out id, out event_id, out data, out timestamp);
            event (id, event_id, data, timestamp);
        }
        return {};
    }

    public bool about_to_show (int id) throws DBusError, IOError {
        return false;
    }

    public void about_to_show_group (int[] ids, out int[] updates_needed, out int[] id_errors)
                                     throws DBusError, IOError {
        updates_needed = {};
        id_errors = {};
    }

    public uint version { get {return 3;} }
    public string text_direction { owned get {return "ltr";} }
    public string status { owned get {return "normal";} }
    public string[] icon_theme_path { owned get {return {};} }

    public signal void items_properties_updated ([DBus (signature = "a(ia{sv})")] Variant updated_props,
                                                 [DBus (signature = "a(ias)")] Variant removed_props);
    public signal void layout_updated (uint revision, int parent);
    public signal void item_activation_requested (int id, uint timestamp);
}
