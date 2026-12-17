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
    private static NoteData? last_deleted = null;
    private static Jorts.RandomBag random_bag;

    public Gee.ArrayList<unowned StickyNoteWindow> open_notes;

    /**
     * sandbranch: a note was added, removed, shown, hidden or renamed (the tray rebuilds its menu)
     */
    public signal void notes_changed ();
    private Jorts.Storage storage;

    private unowned Jorts.Application application;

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
     */
    public void init () {
        debug ("Opening all sticky notes now!");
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
        if (data == null || !data.hidden) {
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

        last_deleted = note.packaged ();

        var action_restore = application.lookup_action (Application.ACTION_RESTORE_LAST);
        ((SimpleAction)action_restore).set_enabled (true);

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

    public void restore_last_deleted () {
        debug ("Restoring last deleted");

        if (last_deleted == null) {
            return;
        }

        last_deleted.hidden = false;
        // sandbranch: its Nextcloud copy was deleted with it, so upload it as a new note
        last_deleted.nc_id = 0;
        last_deleted.nc_etag = "";
        create_note (last_deleted);

        var action_restore = application.lookup_action (Application.ACTION_RESTORE_LAST);
        ((SimpleAction)action_restore).set_enabled (false);

        last_deleted = null;
    }
}
