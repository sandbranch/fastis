/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
 * Responsible for keeping track of various Sticky Notes windows
 * It does its thing on its own. Make sure to call init() to summon all notes from storage
 */
public class Jorts.NoteManager : Object {

    inline const string STORAGE_FILENAME = "saved_state.json";

    private static uint debounce_timer_id;
    private static bool saving_lock = true;
    private static Jorts.RandomBag random_bag;

    public Gee.ArrayList<unowned StickyNoteWindow> open_notes;

    /**
     * sandbranch: a note was added, removed, shown, hidden or renamed (the tray rebuilds its menu)
     */
    public signal void notes_changed ();
    private Jorts.Storage storage;

    private unowned Jorts.Application application;

    // sandbranch: true while init loads notes without showing them (see init)
    private bool quiet = false;

    construct {
        open_notes = new Gee.ArrayList<unowned StickyNoteWindow> ();
        storage = new Jorts.Storage (STORAGE_FILENAME);
        application = ((Jorts.Application)GLib.Application.get_default ());
        random_bag = new Jorts.RandomBag ();
    }

    /**
     * Retrieve data from storage, and loop through it to create notes
     * Keep an active list of Windows.
     * We do not do this at construct time so we stay flexible whenever we want to init
     * NoteManager is also created too early by the app for new windows
     *
     * sandbranch: with quiet, the notes are loaded but none is shown. GNOME Shell starts
     * Fästis this way (D-Bus activation) to search the notes; show_held_back shows the
     * ones that would have opened, once Fästis is started for real.
     */
    public void init (bool quiet = false) {
        debug ("Opening all sticky notes now!");
        this.quiet = quiet;
        Json.Array loaded_data = storage.load ();

        if (loaded_data.get_length () == 0) {
            // sandbranch: first start, a few notes that show what Fästis does
            debug ("No note in storage! Showing the welcome notes\n");
            foreach (var note_data in Jorts.Welcome.create ()) {
                create_note (note_data);
            }

        } else {
            foreach (var json_data in loaded_data.get_elements ()) {
                var json_obj = json_data.dup_object ();
                var note_data = new NoteData.from_json (json_obj);

                debug ("Loaded: %s\n", note_data.title);
                create_note (note_data);
            }
        }

        saving_lock = false;
        this.quiet = false;

        // sandbranch: reminders, checked every half minute (survives suspend and clock
        // changes); one missed while Fästis was not running comes up at start
        Timeout.add_seconds (30, () => {check_reminders (); return Source.CONTINUE;});
        Idle.add (() => {check_reminders (); return Source.REMOVE;});
    }

    /**
     * sandbranch: brings up the notes whose reminder is due, with a notification
     */
    public void check_reminders () {
        var now = GLib.get_real_time () / 1000000;
        foreach (unowned var note in open_notes) {
            if (note.note_remind_at <= 0 || note.note_remind_at > now) {continue;}
            note.note_remind_at = 0;

            var title = note.note_title.strip ();
            var notification = new GLib.Notification (title != "" ? title : _("Untitled note"));
            var body = note.note_content.strip ();
            if (body.char_count () > 200) {body = body.substring (0, body.index_of_nth_char (200)) + "…";}
            notification.set_body (body);
            notification.set_default_action_and_target_value (Application.ACTION_PREFIX + Application.ACTION_SHOW_NOTE,
                                                              new Variant.string (note.note_id));
            application.send_notification ("reminder-" + note.note_id, notification);
            show_note (note);
            save_all ();
        }
    }

    /**
     * Create new instances of {@link Jorts.StickyNoteWindow} representing a sticky note
     * Should we have data, we can pass it off, else create from random data
     * If we have data, nice, just load it into a new instance. Else we do a lil new note
     *
     * @param optionally a {@link Jorts.NoteData} to make into a sticky note
     */
    public StickyNoteWindow create_note (NoteData? data = null) {
        debug ("Lets do a note");
        Jorts.StickyNoteWindow note;
        Gtk.Application app = ((Gtk.Application) GLib.Application.get_default ());

        if (data != null) {
            note = new StickyNoteWindow (data) {
                application = app
            };
            random_bag.remove (data.theme);

        } else {
            var random_data = new NoteData ();
            random_data.theme = random_bag.next_theme ();


            note = new StickyNoteWindow (random_data) {
                application = app
            };
        }

        /* LETSGO */
        open_notes.add (note);
        note.notify["visible"].connect (() => notes_changed ());
        note.notify["title"].connect (() => notes_changed ());

        // sandbranch: a note closed (hidden) last session stays hidden until asked for
        if (quiet) {
            note.held_back = true;
        } else if (data == null || !data.hidden) {
            note.show ();
            note.present ();
        }
        notes_changed ();
        return note;
    }

    /**
     * sandbranch: close a note without deleting it. It stays in storage and in the tray.
     */
    public void hide_note (StickyNoteWindow note) {
        note.set_visible (false);
        immediately_save ();
    }

    /**
     * sandbranch: bring a hidden note back, or raise a shown one
     */
    public void show_note (StickyNoteWindow note) {
        note.present ();
        note.touch ();
    }

    /**
     * sandbranch: after a quiet start, show the notes that a normal start would have shown
     */
    public void show_held_back () {
        foreach (unowned var note in open_notes) {
            if (note.held_back && !note.packaged ().hidden) {
                note.show ();
                note.present ();
            }
        }
    }

    public void show_all () {
        foreach (unowned var note in open_notes) {
            note.present ();
        }
        immediately_save ();
    }

    public void hide_all () {
        foreach (unowned var note in open_notes) {
            note.set_visible (false);
        }
        immediately_save ();
    }

    /**
     * sandbranch: the groups notes are in, sorted, without "" (no group)
     */
    public Gee.List<string> groups () {
        var set = new Gee.TreeSet<string> ((a, b) => a.collate (b));
        foreach (unowned var note in open_notes) {
            if (note.note_group != "") {set.add (note.note_group);}
        }
        var list = new Gee.ArrayList<string> ();
        list.add_all (set);
        return list;
    }

    /**
     * sandbranch: show or hide the notes of one group
     */
    public void show_group (string group) {
        foreach (unowned var note in open_notes) {
            if (note.note_group == group) {note.present ();}
        }
        immediately_save ();
    }

    public void hide_group (string group) {
        foreach (unowned var note in open_notes) {
            if (note.note_group == group) {note.set_visible (false);}
        }
        immediately_save ();
    }

    /**
     * sandbranch: put a note in a group ("" for none)
     */
    public void set_group (StickyNoteWindow note, string group) {
        var g = NextcloudSync.normal_group (group);
        if (note.note_group == g) {return;}
        note.note_group = g;
        note.has_changed ();
        notes_changed ();
    }

    /**
     * sandbranch: hide every note if any is showing, otherwise show them all (the tray
     * icon's click and fastis --toggle)
     */
    public void toggle_all () {
        if (visible_count () > 0) {
            hide_all ();
        } else {
            show_all ();
        }
    }

    public uint visible_count () {
        uint n = 0;
        foreach (unowned var note in open_notes) {
            if (note.visible) {n++;}
        }
        return n;
    }

    /**
     * sandbranch: the most recently used notes, newest first
     */
    public Gee.List<unowned StickyNoteWindow> recent (int max) {
        var sorted = new Gee.ArrayList<unowned StickyNoteWindow> ();
        sorted.add_all (open_notes);
        sorted.sort ((a, b) => {
            if (a.last_active == b.last_active) {return 0;}
            return a.last_active > b.last_active ? -1 : 1;
        });
        if (sorted.size > max) {
            return sorted.slice (0, max);
        }
        return sorted;
    }

    /**
     * Delete a note by remove it from the active list and closing its window
     */
    /**
     * sandbranch: emitted after every save, so sync can push soon after an edit
     */
    public signal void saved ();

    /**
     * sandbranch: a deleted note that was on Nextcloud is deleted there too
     */
    public signal void deleted_from_server (int64 nc_id);

    public void delete_note (StickyNoteWindow note, bool also_on_server = true) {
        if (also_on_server && note.nc_id > 0) {
            deleted_from_server (note.nc_id);
        }

        //debug ("Removing a note…");

        // sandbranch: kept in notes/deleted/, for Ctrl+R and the tray's Recently deleted
        storage.trash (note.packaged ());

        open_notes.remove (note);
        application.remove_window ((Gtk.Window)note);
        notes_changed ();

        note.close ();
        note.dispose ();
        note.destroy ();
        note = null;

        immediately_save ();
    }

    /**
     * Cue to immediately write from the active list to the storage
     */
    public void save_all () {
        //debug ("Save the stickies!");
        if (saving_lock) {return;}

        if (debounce_timer_id != 0) {
            GLib.Source.remove (debounce_timer_id);
        }

        debounce_timer_id = Timeout.add (DEBOUNCE, debounce_handler);
    }

    public bool debounce_handler () {
        debounce_timer_id = 0;
        immediately_save ();
        return GLib.Source.REMOVE;
    }

    public void immediately_save () {
        var array = new Json.Array ();

        foreach (unowned Jorts.StickyNoteWindow note in open_notes) {
            var data = note.packaged ();
            var object = data.to_json ();
            array.add_object_element (object);
        };

        storage.save (array);
        saved ();
    }

    public void new_note () {
        //debug ("New Note");
        create_note ();
    }

    /**
     * sandbranch: a new note holding the text on the clipboard. On Wayland an app may only
     * see the clipboard while it has focus, so it is read now and, if that gave nothing,
     * again when the new note gets focus.
     */
    public void new_note_from_clipboard () {
        var note = create_note ();
        paste_clipboard_into.begin (note, (obj, res) => {
            if (paste_clipboard_into.end (res)) {return;}
            ulong handler = 0;
            handler = note.notify["is-active"].connect (() => {
                if (!note.is_active) {return;}
                note.disconnect (handler);
                paste_clipboard_into.begin (note);
            });
        });
    }

    private async bool paste_clipboard_into (StickyNoteWindow note) {
        string? text = null;
        try {
            text = yield note.get_clipboard ().read_text_async (null);
        } catch (Error e) {
            debug ("Clipboard: %s", e.message);
        }
        if (text == null || text.strip () == "") {return false;}
        if (!open_notes.contains (note) || note.note_content != "") {return true;}
        note.note_content = text;
        return true;
    }

    /**
     * sandbranch: deleted notes, newest first, from notes/deleted/ (so this survives a
     * restart)
     */
    public Gee.List<DeletedNote> recently_deleted (int max) {
        return storage.list_deleted (max);
    }

    public void restore_last_deleted () {
        debug ("Restoring last deleted");
        var newest = storage.list_deleted (1);
        if (newest.size > 0) {
            restore_deleted (newest[0].data.id);
        }
    }

    public void restore_deleted (string id) {
        var data = storage.take_deleted (id);
        if (data == null) {return;}
        data.hidden = false;
        // Its Nextcloud copy was deleted with it, so it goes up as a new note
        data.nc_id = 0;
        data.nc_etag = "";
        data.nc_base = "";
        data.nc_title_base = "";
        data.nc_readonly = false;
        create_note (data);
        immediately_save ();
    }
}
