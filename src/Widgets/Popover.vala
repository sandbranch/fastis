/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
* The popover menu to tweak individual notes
* Contains a setting for color, one for monospace font, one for zoom
*/
public class Jorts.Popover : Gtk.Popover {

    private Jorts.ColorBox color_box;
    private Jorts.MonospaceBox monospace_box;
    private Jorts.ZoomBox font_size_box;

    public Themes color {
        get {return color_box.color;}
        set {color_box.color = value;}
    }

    public bool monospace {
        get {return monospace_box.monospace;}
        set {on_monospace_changed (value);}
    }

    public int zoom { set {font_size_box.zoom = value;}}
    public signal void theme_changed (Jorts.Themes selected);

    public Popover () {
        Object (
            position: Gtk.PositionType.TOP,
            halign: Gtk.Align.END,
            // sandbranch: the menu button is in the window's corner, so the menu is
            // pushed sideways and its pointer would land on its rounded corner
            has_arrow: false
        );
    }

    static construct {
        add_binding_action (Gdk.Key.plus, Gdk.ModifierType.CONTROL_MASK, ZoomedWindow.ACTION_PREFIX + ZoomedWindow.ACTION_ZOOM_IN, null);
        add_binding_action (Gdk.Key.equal, Gdk.ModifierType.CONTROL_MASK, ZoomedWindow.ACTION_PREFIX + ZoomedWindow.ACTION_ZOOM_DEFAULT, null);
        add_binding_action (48, Gdk.ModifierType.CONTROL_MASK, ZoomedWindow.ACTION_PREFIX + ZoomedWindow.ACTION_ZOOM_DEFAULT, null);
        add_binding_action (Gdk.Key.minus, Gdk.ModifierType.CONTROL_MASK, ZoomedWindow.ACTION_PREFIX + ZoomedWindow.ACTION_ZOOM_OUT, null);

        add_binding_action (Gdk.Key.n, Gdk.ModifierType.CONTROL_MASK, Application.ACTION_PREFIX + Application.ACTION_NEW, null);
        add_binding_action (Gdk.Key.w, Gdk.ModifierType.CONTROL_MASK, StickyNoteWindow.ACTION_PREFIX + StickyNoteWindow.ACTION_DELETE, null);
        add_binding_action (Gdk.Key.l, Gdk.ModifierType.CONTROL_MASK, NoteView.ACTION_PREFIX + NoteView.ACTION_FOCUS_TITLE, null);
        add_binding_action (Gdk.Key.g, Gdk.ModifierType.CONTROL_MASK, NoteView.ACTION_PREFIX + NoteView.ACTION_SHOW_MENU, null);
        add_binding_action (Gdk.Key.o, Gdk.ModifierType.CONTROL_MASK, NoteView.ACTION_PREFIX + NoteView.ACTION_SHOW_MENU, null);
        add_binding_action (Gdk.Key.m, Gdk.ModifierType.CONTROL_MASK, NoteView.ACTION_PREFIX + NoteView.ACTION_TOGGLE_MONO, null);

        add_binding_action (Gdk.Key.F12, Gdk.ModifierType.SHIFT_MASK, TextView.ACTION_PREFIX + TextView.ACTION_TOGGLE_LIST, null);
   }

    construct {
        var view = new Jorts.Box (VERTICAL, SINGLE) {
            margin_top = SPACING_DOUBLE,
            margin_bottom = SPACING_DOUBLE,
            margin_start = SPACING_DOUBLE,
            margin_end = SPACING_DOUBLE
        };

        color_box = new Jorts.ColorBox ();
        monospace_box = new Jorts.MonospaceBox ();
        font_size_box = new Jorts.ZoomBox ();

        // sandbranch: lock, pin, duplicate, remind, group; reminder and group choices fold out below
        var note_actions = new Jorts.NoteActionsBox ();
        view.append (note_actions);
        var reminder = new Gtk.Revealer () {
            child = new Jorts.ReminderBox (),
            transition_type = Gtk.RevealerTransitionType.SLIDE_DOWN
        };
        note_actions.remind_button.bind_property ("active", reminder, "reveal-child", BindingFlags.SYNC_CREATE);
        view.append (reminder);
        var group_box = new Jorts.GroupBox ();
        var grouping = new Gtk.Revealer () {
            child = group_box,
            transition_type = Gtk.RevealerTransitionType.SLIDE_DOWN
        };
        note_actions.group_button.bind_property ("active", grouping, "reveal-child", BindingFlags.SYNC_CREATE);
        note_actions.group_button.toggled.connect (() => {
            if (note_actions.group_button.active) {group_box.focus_name ();}
        });
        closed.connect (() => {
            note_actions.remind_button.active = false;
            note_actions.group_button.active = false;
        });
        view.append (grouping);
        view.append (color_box);
        view.append (monospace_box);
        view.append (font_size_box);

        child = view;

        // Propagate settings changes to the higher level
        color_box.theme_changed.connect ((theme) => {theme_changed (theme);});

        // Allow zooming shenanigans from popover
        ((Gtk.Widget)this).realize.connect (on_realize);
    }

    // This fails at construct time apparently
    private void on_realize () {
        var zoomed_window = (ZoomedWindow)(this.get_ancestor (typeof (ZoomedWindow)));

        var keypress_controller = new Gtk.EventControllerKey ();
        var scroll_controller = new Gtk.EventControllerScroll (VERTICAL) {
            propagation_phase = Gtk.PropagationPhase.CAPTURE
        };
        var gesturezoom_controller = new Gtk.GestureZoom ();

        ((Gtk.Widget)this).add_controller (keypress_controller);
        ((Gtk.Widget)this).add_controller (scroll_controller);
        ((Gtk.Widget)this).add_controller (gesturezoom_controller);

        keypress_controller.key_pressed.connect (zoomed_window.on_key_press_event);
        keypress_controller.key_released.connect (zoomed_window.on_key_release_event);
        scroll_controller.scroll.connect (zoomed_window.on_scroll);
        gesturezoom_controller.scale_changed.connect (zoomed_window.on_pinch);
    }

    /**
    * Switches the .monospace class depending on the note setting
    */
    private void on_monospace_changed (bool monospace) {
        debug ("Updating monospace to %s".printf (monospace.to_string ()));
        monospace_box.monospace = monospace;
        Jorts.NoteData.latest_mono = monospace;
    }

    ~Popover () {
        //debug ("Destroyed");
    }
}
