/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

 public class Jorts.NoteView : Gtk.Box, Zoomable {
    public Gtk.HeaderBar headerbar;
    public Jorts.EditableLabel editablelabel;
    public Jorts.TextView textview;
    public Jorts.ActionBar actionbar;
    public Jorts.Popover popover;

    public Gtk.MenuButton emoji_button;
    public Gtk.EmojiChooser emojichooser_popover;
    public Gtk.MenuButton menu_button;

    public Gtk.ScrolledWindow scrolled;

    /**
     * The content of the EditableLabel (the "Sticky Note title")
     */
    public string title {
        owned get { return editablelabel.text;}
        set { editablelabel.text = value;}
    }

    /**
     * The content of the TextView (the "Sticky Note text")
     */
    public string content {
        owned get { return textview.text;}
        set { textview.text = value;}
    }

    /**
     * Whether the view uses the default monospaced font
     */
    public bool monospace {
        get { return textview.monospace;}
        set {
            editablelabel.monospace = value;
            textview.monospace = value;
            popover.monospace = value;
            NoteData.latest_mono = value;
        }
    }

    /**
     * The Theme used by the View (the "Sticky Note color")
     */
    public Themes color {
        get { return popover.color;}
        set { popover.color = value;}
    }

    /**
     * Whether unfocused text is scribbled
     */
    public bool scribble {
        get {
            return STYLE_SCRIBBLED in css_classes;
        }
        set {
            if (value) {
                add_css_class (STYLE_SCRIBBLED);
                return;
            }
            remove_css_class (STYLE_SCRIBBLED);
        }
    }

    /**
     * Connect to this signal to know whenever something has changed
     */
    public signal void changed ();

    public SimpleActionGroup actions { get; construct; }
    public const string ACTION_PREFIX = "noteview.";
    public const string ACTION_FOCUS_TITLE = "action-focus-title";
    public const string ACTION_SHOW_EMOJI = "action-show-emoji";
    public const string ACTION_SHOW_MENU = "action-show-menu";
    public const string ACTION_TOGGLE_MONO = "action-toggle-mono";

    private const GLib.ActionEntry[] ACTION_ENTRIES = {
        { ACTION_FOCUS_TITLE, action_focus_title},
        { ACTION_SHOW_EMOJI, action_show_emoji},
        { ACTION_SHOW_MENU, action_show_menu},
        { ACTION_TOGGLE_MONO, action_toggle_mono},
    };

    public NoteView () {
        Object (
            orientation: Gtk.Orientation.VERTICAL,
            spacing: 0
        );
    }

    construct {
        actions = new SimpleActionGroup ();
        actions.add_action_entries (ACTION_ENTRIES, this);

        // Translation view
        unowned var app = ((Gtk.Application) GLib.Application.get_default ());
        app.set_accels_for_action (ACTION_PREFIX + ACTION_FOCUS_TITLE, {"<Control>L"});
        app.set_accels_for_action (ACTION_PREFIX + ACTION_SHOW_EMOJI, {"<Control>period"});
        app.set_accels_for_action (ACTION_PREFIX + ACTION_SHOW_MENU, {"<Control>G", "<Control>O"});
        app.set_accels_for_action (ACTION_PREFIX + ACTION_TOGGLE_MONO, {"<Control>m"});

        headerbar = new Gtk.HeaderBar () {
            show_title_buttons = false
        };
        headerbar.add_css_class ("flat");
        headerbar.add_css_class ("headertitle");

        // Defime the label you can edit. Which is editable.
        editablelabel = new Jorts.EditableLabel ();
        headerbar.set_title_widget (editablelabel);

        // sandbranch: close without deleting, top right where people look for it.
        // The note stays in the tray menu.
        var close_button = new Gtk.Button () {
            action_name = StickyNoteWindow.ACTION_PREFIX + StickyNoteWindow.ACTION_HIDE,
            icon_name = "window-close-symbolic",
            valign = Gtk.Align.CENTER,
            tooltip_markup = Jorts.markup_accel_tooltip (
                {"<Control>w"},
                _("Close sticky note (keeps it, reopen it from the tray)")
            ),
            has_frame = false
        };
        close_button.add_css_class (STYLE_THEMEDBUTTON);
        close_button.add_css_class ("note-close");
        headerbar.pack_end (close_button);

        textview = new Jorts.TextView ();
        scrolled = new Gtk.ScrolledWindow () {
            child = textview,
            hscrollbar_policy = Gtk.PolicyType.NEVER
        };

        actionbar = new Jorts.ActionBar ();

        emoji_button = actionbar.emoji_button;
        emojichooser_popover = actionbar.emojichooser_popover;

        menu_button = actionbar.menu_button;
        popover = (Jorts.Popover)menu_button.popover;

        append (headerbar);
        append (scrolled);
        append (actionbar);

        // sandbranch: the fold-out formatting bar, below the bottom bar; it goes with the
        // bottom bar when that is hidden (Ctrl+T)
        var formatbar = new Jorts.FormatBar ();
        actionbar.actionbar.bind_property ("revealed", formatbar, "visible", BindingFlags.SYNC_CREATE);
        append (formatbar);


        /***************************************************/
        /*              CONNECTS AND BINDS                 */
        /***************************************************/

        emojichooser_popover.show.connect (randomize_emote_button);
        emojichooser_popover.emoji_picked.connect (on_emoji_picked);

        //Application.settings.bind ("hide-bar", actionbar, "revealed", SettingsBindFlags.INVERT_BOOLEAN);
        //textview.bind_property ("on_list_item", actionbar.list_button, "active", GLib.BindingFlags.DEFAULT);

    }

    // Randomize the button emoji when clicked
    private void randomize_emote_button () {
        debug ("Emote requested!");
        emoji_button.icon_name = Jorts.Utils.random_emote (emoji_button.icon_name);
    }

    private void on_emoji_picked (string emoji) {
        debug ("Emote picked!");
        textview.buffer.insert_at_cursor (emoji, -1);
        set_focus_child (textview);
    }

    private void action_focus_title () {editablelabel.editing = true;}
    private void action_show_emoji () {emoji_button.activate ();}
    private void action_show_menu () {menu_button.activate ();}
    private void action_toggle_mono () {monospace = !monospace;}

    public void on_zoom_changed (int new_zoom) {
        textview.queue_refresh_indentation ();

        // Adapt headerbar size to avoid weird flickering
        headerbar.height_request = Jorts.Zoom.from_int (new_zoom).to_ui_size ();

        // Reflect the number in the popover
        popover.zoom = new_zoom;

        // Keep it for next new notes
        NoteData.latest_zoom = new_zoom;

        //window.has_changed ();
    }

    ~NoteView () {
        actionbar.destroy ();
        //debug ("Destroyed");
    }
}
