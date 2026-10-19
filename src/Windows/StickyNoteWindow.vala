/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */


/**
* Represents a Sticky Note, with its own settings and content
* There is a View, which contains the text
* There is a Popover, which manages the per-window settings (Tail wagging the dog situation)
* Can be packaged into a noteData file for convenient storage
* Reports to the NoteManager for saving
*/
public class Jorts.StickyNoteWindow : Gtk.ApplicationWindow {

    public signal void changed ();
    public signal void delete_request (StickyNoteWindow sticky_note);

    public Jorts.NoteView view;
    public Popover popover;
    public TextView textview;

    private Jorts.ZoomedWindow zoomed_window;
    private Jorts.ScribblyController scribbly_controller;
    private Jorts.ColorController color_controller;

    public const string ACTION_PREFIX = "win.";
    public const string ACTION_DELETE = "action_delete";

    public static Gee.MultiMap<string, string> action_accelerators;
    private const GLib.ActionEntry[] ACTION_ENTRIES = {
        {ACTION_DELETE, action_delete}
    };

    public string note_title {
        owned get {return view.title.dup ();}
        set {view.title = value;}
    }

    public string note_content {
        owned get {return view.content.dup ();}
        set {view.content = value;}
    }

    public Themes note_theme {
        get {return color_controller.theme;}
        set {color_controller.theme = value;}
    }

    public int note_zoom {
        get {return zoomed_window.zoom;}
        set {zoomed_window.zoom = value;}
    }

    public bool note_monospace {
        get {return view.monospace;}
        set {view.monospace = value;}
    }

    public StickyNoteWindow (NoteData notedata) {
        Object (
            titlebar: new Gtk.Grid () {visible = false},
            note_title: notedata.title,
            note_content: notedata.content,
            note_theme: notedata.theme,
            note_zoom: notedata.zoom,
            note_monospace: notedata.monospace,
            default_width: notedata.width,
            default_height: notedata.height
        );
    }

    construct {
        Intl.setlocale ();
        debug ("New StickyNoteWindow instance!");

        /* ---- WINDOW STUFF ---- */

        var actions = new SimpleActionGroup ();
        actions.add_action_entries (ACTION_ENTRIES, this);
        insert_action_group ("win", actions);

        unowned var app = ((Gtk.Application)GLib.Application.get_default ());
        app.set_accels_for_action (ACTION_PREFIX + ACTION_DELETE, {"<Control>W"});

        add_css_class (STYLE_ANIMATED);
        add_css_class (STYLE_THEMED);

        // We delegate managing colors to this thing
        color_controller = new Jorts.ColorController (this);

        // Gtk bug: Backdrop is not set when a window is first created and shown. Only after it gets focused at least once
        // We need it set so if the scribbling feature is on, background notes gets scribbled properly
        // Report: https://gitlab.gnome.org/GNOME/gtk/-/work_items/8211
        set_state_flags (Gtk.StateFlags.BACKDROP, false);


        /* ---- VIEW ---- */

        view = new NoteView ();
        scribbly_controller = new Jorts.ScribblyController (view);

        zoomed_window = new ZoomedWindow () {
            child = view
        };



#if DEVEL
        title = _("%s - Jorts (Development)").printf (view.title);
        add_css_class (STYLE_DEVEL);
#else
        title = _("%s - Jorts").printf (view.title);
#endif


        textview = view.textview;
        popover = view.popover;

        insert_action_group ("noteview", view.actions);
        insert_action_group ("textview", textview.actions);
        insert_action_group ("zoomed_window", zoomed_window.actions);

        set_child (zoomed_window);
        set_focus (zoomed_window);


        /***************************************************/
        /*              CONNECTS AND BINDS                 */
        /***************************************************/


        // Save when title or text have changed
        view.editablelabel.changed.connect (on_editable_changed);
        view.textview.buffer.changed.connect (has_changed);
        popover.theme_changed.connect (color_controller.on_color_changed);
        zoomed_window.changed.connect (has_changed);
    }

    /**
    * Simple handler for the EditableLabel
    */
    private void on_editable_changed () {
        //TRANSLATORS: "%s" is replaced by a specific sticky note title
        //Ex: "To remember - Jorts"
        //The text is shown in overviews of all open windows, accompanying the window
#if DEVEL
        title = _("%s - Jorts (Development)").printf (view.title);
#else
        title = _("%s - Jorts").printf (view.title);
#endif
        has_changed ();
    }

    /**
    * Package the note into a NoteData and pass it back.
    * Used by NoteManager to pass all informations conveniently for storage
    */
    public NoteData packaged () {
        debug ("Packaging into a noteData…");

        int this_width ; int this_height;
        get_default_size (out this_width, out this_height);

        var data = new NoteData () {
            title = note_title,
            content = note_content,
            theme = note_theme,
            monospace = note_monospace,
            zoom = note_zoom,
            width = this_width,
            height = this_height
        };

        return data;
    }

    public void has_changed () {
        unowned var app = ((Gtk.Application)GLib.Application.get_default ());
        app.activate_action (Application.ACTION_SAVE, null);
        changed ();
    }

    private void action_delete () {
        Application.note_manager.delete_note (this);
        delete_request (this);
    }

    ~StickyNoteWindow () {
        debug ("Destroying %s", view.title);
        view.editablelabel.changed.disconnect (on_editable_changed);
        view.textview.buffer.changed.disconnect (has_changed);
        popover.theme_changed.disconnect (color_controller.on_color_changed);

        popover = null;
        textview = null;
        view = null;
        zoomed_window = null;

        color_controller = null;
        scribbly_controller = null;
        application = null;
    }
}
