/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
 * We use Adw.Bin to subclass ActionBar
 *
 * Everything is kept there but most widgets are public
 */
 public class Jorts.ActionBar : Adw.Bin {

    public Gtk.ActionBar actionbar;
    public Gtk.Button list_button;
    public Gtk.ToggleButton format_button;   // sandbranch: opens the formatting bar
    public Gtk.MenuButton emoji_button;
    public Gtk.EmojiChooser emojichooser_popover;
    public Gtk.MenuButton menu_button;
    public Gtk.WindowHandle handle;
    public Jorts.Popover popover;

    const int REVEAL_DELAY = 250;   // in ms

    const int ICON_SIZE = 32;

    construct {

        /* **** LEFT **** */
        var new_item = new Gtk.Button () {
            action_name = Application.ACTION_PREFIX + Application.ACTION_NEW,
            icon_name = "list-add-symbolic",
            width_request = ICON_SIZE,
            height_request = ICON_SIZE,
            tooltip_markup = Jorts.markup_accel_tooltip (
                {"<Control>n"},
                //TRANSLATORS: The 5 next ones are tooltips for buttons. You are not constrained by space
                _("New sticky note")
            ),
            has_frame = false
        };
        new_item.add_css_class (STYLE_THEMEDBUTTON);

        var delete_item = new Gtk.Button () {
            action_name = StickyNoteWindow.ACTION_PREFIX + StickyNoteWindow.ACTION_DELETE,
            icon_name = "edit-delete-symbolic",
            width_request = ICON_SIZE,
            height_request = ICON_SIZE,
            tooltip_markup = Jorts.markup_accel_tooltip (
                {"<Control><Shift>w"},
                _("Delete sticky note")
            ),
            has_frame = false
        };
        delete_item.add_css_class (STYLE_THEMEDBUTTON);


        /* **** RIGHT **** */
        list_button = new Gtk.Button () {
            action_name = TextView.ACTION_PREFIX + TextView.ACTION_TOGGLE_LIST,
            icon_name = "view-list-symbolic",
            width_request = ICON_SIZE,
            height_request = ICON_SIZE,
            tooltip_markup = Jorts.markup_accel_tooltip (
                TextView.ACCELS_LIST,
                _("Bullet list")
            ),
            has_frame = false
        };
        list_button.add_css_class (STYLE_THEMEDBUTTON);

        format_button = new Gtk.ToggleButton () {
            icon_name = "fastis-chevron-down-symbolic",
            width_request = ICON_SIZE,
            height_request = ICON_SIZE,
            tooltip_text = _("More formatting"),
            has_frame = false,
            focus_on_click = false
        };
        format_button.add_css_class (STYLE_THEMEDBUTTON);
        format_button.add_css_class ("format-toggle");   // no shading when open: the chevron says it
        Application.settings.bind (KEY_FORMATBAR, format_button, "active", SettingsBindFlags.DEFAULT);
        format_button.bind_property ("active", format_button, "icon-name", BindingFlags.SYNC_CREATE,
            (b, from, ref to) => {to = from.get_boolean () ? "fastis-chevron-up-symbolic" : "fastis-chevron-down-symbolic"; return true;});

        emojichooser_popover = new Gtk.EmojiChooser ();
        Kaomoji.extend (emojichooser_popover);   // sandbranch
        emoji_button = new Gtk.MenuButton () {
            popover = emojichooser_popover,
            icon_name = Jorts.Utils.random_emote (),
            width_request = ICON_SIZE,
            height_request = ICON_SIZE,
            tooltip_markup = Jorts.markup_accel_tooltip (
                {"<Control>period"},
                _("Insert emoji")
            ),
            has_frame = false
        };
        emoji_button.add_css_class (STYLE_THEMEDBUTTON);

        popover = new Jorts.Popover ();
        menu_button = new Gtk.MenuButton () {
            popover = popover,
            icon_name = "open-menu-symbolic",
            width_request = ICON_SIZE,
            height_request = ICON_SIZE,
            tooltip_markup = Jorts.markup_accel_tooltip (
                {"<Control>g", "<Control>o"},
                _("Preferences for this sticky note")
            ),
            has_frame = false,
            direction = Gtk.ArrowType.UP
        };
        menu_button.add_css_class (STYLE_THEMEDBUTTON);

        /* **** Widget **** */
        actionbar = new Gtk.ActionBar () {
            hexpand = true
        };
        actionbar.revealed = false;
        // sandbranch: the arrow for the formatting row in the left corner (the row spans the
        // whole width); the note menu stays in the right corner
        actionbar.pack_start (format_button);
        actionbar.pack_start (new_item);
        actionbar.pack_start (delete_item);
        actionbar.pack_end (menu_button);
        actionbar.pack_end (emoji_button);
        actionbar.pack_end (list_button);

        handle = new Gtk.WindowHandle () {
            child = actionbar
        };

        child = handle;


        /***************************************************/
        /*              CONNECTS AND BINDS                 */
        /***************************************************/

        // Randomize-skip emoji icon
        emojichooser_popover.show.connect (on_emoji_popover);

        // Respect animation settings for showing ui elements
        unowned var gtk_settings = Gtk.Settings.get_default ();
        if (gtk_settings.gtk_enable_animations && !Application.settings.hide_bar) {
            actionbar.revealed = false;
            realize.connect_after (delayed_show);

        } else {
            bind_hidebar ();
        }
    }

    /**
     * Show Actionbar shortly after the window is shown
     *
     * This is more for the Aesthetic
     */
    private void delayed_show () {
        debug ("delayed show");
        Timeout.add_once (REVEAL_DELAY, bind_hidebar);
        realize.disconnect (delayed_show);
    }

    private void bind_hidebar () {
        debug ("Bind hidebar");

        Application.settings.bind (
            KEY_HIDEBAR,
            actionbar,
            "revealed",
            SettingsBindFlags.INVERT_BOOLEAN);
    }

    /**
     * Allow control of when to respect the hide-bar setting
     *
     * StickyNoteWindow will decide itself whether to show immediately or not
     */
    public void reveal_bind () {
        Application.settings.bind (KEY_HIDEBAR,
            actionbar, "revealed",
            SettingsBindFlags.INVERT_BOOLEAN);
    }

    // Skip the current icon to avoid picking it twice
    private void on_emoji_popover () {
        debug ("Emote requested!");

        emoji_button.set_icon_name (
            Jorts.Utils.random_emote (
                emoji_button.icon_name
            )
        );
    }

    ~ActionBar () {
        //debug ("Destroyed");
    }
}
