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
    private Gtk.Button lock_badge;   // sandbranch
    private Gtk.Button remind_badge; // sandbranch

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

        // sandbranch: a closed padlock, top left, only while the note is locked; clicking
        // it unlocks
        lock_badge = new Gtk.Button () {
            action_name = StickyNoteWindow.ACTION_PREFIX + StickyNoteWindow.ACTION_LOCK,
            icon_name = "fastis-locked-symbolic",
            valign = Gtk.Align.CENTER,
            has_frame = false,
            visible = false
        };
        lock_badge.add_css_class (STYLE_THEMEDBUTTON);
        lock_badge.add_css_class ("note-lock");
        headerbar.pack_start (lock_badge);

        // sandbranch: an alarm clock while a reminder is set; clicking it opens the menu
        remind_badge = new Gtk.Button () {
            action_name = ACTION_PREFIX + ACTION_SHOW_MENU,
            icon_name = "alarm-symbolic",
            valign = Gtk.Align.CENTER,
            has_frame = false,
            visible = false
        };
        remind_badge.add_css_class (STYLE_THEMEDBUTTON);
        remind_badge.add_css_class ("note-lock");
        headerbar.pack_start (remind_badge);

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

    /**
     * sandbranch: a locked note shows a padlock and cannot be edited. readonly: shared on
     * Nextcloud without edit rights, so it cannot be unlocked here either.
     */
    public void set_locked (bool locked, bool readonly) {
        textview.set_locked (locked);
        editablelabel.locked = locked;
        emoji_button.sensitive = !locked;
        lock_badge.visible = locked;
        lock_badge.add_css_class ("locked");
        lock_badge.tooltip_markup = readonly
            ? _("Shared with you on Nextcloud as read-only")
            : Jorts.markup_accel_tooltip (StickyNoteWindow.ACCELS_LOCK,
                                          _("Locked: click to unlock"));
    }

    /**
     * sandbranch: shows when this note will remind you, if it will
     */
    public void set_reminder (int64 at) {
        remind_badge.visible = at > 0;
        if (at > 0) {
            var when = new DateTime.from_unix_local (at);
            var today = new DateTime.now_local ();
            var format = when.get_year () == today.get_year () && when.get_day_of_year () == today.get_day_of_year ()
                ? "%H:%M" : "%e %b %H:%M";
            remind_badge.tooltip_text = _("Reminder at %s").printf (when.format (format).strip ());
        }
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
