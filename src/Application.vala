/*
* Copyright (c) 2017-2024 Lains
* Copyright (c) 2025 Stella, Charlie, (teamcons on GitHub) and the Ellie_Commons community
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 2 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*/

public class Jorts.Application : Gtk.Application {

    public static Jorts.Settings settings;
    public static Jorts.NoteManager note_manager;
    private static Jorts.PreferenceWindow preferences;
    private Jorts.TrayIcon? tray_icon = null;    // sandbranch
    public static Jorts.NextcloudSync? sync = null;   // sandbranch
    public static Jorts.Positions positions;           // sandbranch
    public static Jorts.GlobalShortcut shortcut;       // sandbranch
    private bool started = false;                // sandbranch: the first activate opens notes as saved

    // Used for commandline option handling
    public static bool new_note = false;
    public static bool show_pref = false;
    public static bool toggle = false;   // sandbranch

    public const string ACTION_PREFIX = "app.";
    public const string ACTION_QUIT = "action-quit";
    public const string ACTION_TOGGLE_SCRIBBLY = "action-toggle-scribbly";
    public const string ACTION_TOGGLE_ACTIONBAR = "action-toggle-actionbar";
    public const string ACTION_SHOW_PREFERENCES = "action-show-preferences";
    public const string ACTION_NEW = "action-new";
    public const string ACTION_SAVE = "action-save";
    public const string ACTION_RESTORE_LAST = "action-restore-last";
    public const string ACTION_SHOW_ALL = "action-show-all";    // sandbranch
    public const string ACTION_HIDE_ALL = "action-hide-all";    // sandbranch
    public const string ACTION_SHOW_NOTE = "action-show-note";  // sandbranch: by note id
    public const string ACTION_SET_GROUP = "action-set-group";  // sandbranch: (note id, group)

    private const GLib.ActionEntry[] ACTION_ENTRIES = {
        { ACTION_QUIT, on_quit },
        { ACTION_TOGGLE_SCRIBBLY, action_toggle_scribbly },
        { ACTION_TOGGLE_ACTIONBAR, action_toggle_actionbar },
        { ACTION_SHOW_PREFERENCES, action_show_preferences },
        { ACTION_NEW, action_new_note },
        { ACTION_SAVE, action_save_all },
        { ACTION_RESTORE_LAST, action_restore_last },
        { ACTION_SHOW_ALL, action_show_all },
        { ACTION_HIDE_ALL, action_hide_all },
        { ACTION_SHOW_NOTE, action_show_note, "s" },
        { ACTION_SET_GROUP, action_set_group, "(ss)" }
    };

    public Application () {
        Object (
            flags: ApplicationFlags.HANDLES_COMMAND_LINE,
            application_id: APP_ID
        );
    }

    static construct {
        settings = Jorts.Settings.get_default ();
    }

    construct {
        // The localization thingamabob
        Intl.setlocale (LocaleCategory.ALL, "");
        Intl.bindtextdomain (GETTEXT_PACKAGE, LOCALEDIR);
        Intl.bind_textdomain_codeset (GETTEXT_PACKAGE, "UTF-8");
        Intl.textdomain (GETTEXT_PACKAGE);
        //GLib.Environment.set_variable ("LANGUAGE", "pt_br", true);
    }

    /*************************************************/
    public override void startup () {
        debug ("Jorts Startup…");
        base.startup ();
        Gtk.init ();
        Adw.init ();

        add_action_entries (ACTION_ENTRIES, this);
        set_accels_for_action (ACTION_PREFIX + ACTION_QUIT, {"<Control>Q"});
        set_accels_for_action (ACTION_PREFIX + ACTION_SHOW_PREFERENCES, {"<Control>P"});
        set_accels_for_action (ACTION_PREFIX + ACTION_TOGGLE_ACTIONBAR, {"<Control>T"});
        set_accels_for_action (ACTION_PREFIX + ACTION_TOGGLE_SCRIBBLY, {"<Control>H"});
        set_accels_for_action (ACTION_PREFIX + ACTION_NEW, {"<Control>N"});
        set_accels_for_action (ACTION_PREFIX + ACTION_SAVE, {"<Control>S"});
        set_accels_for_action (ACTION_PREFIX + ACTION_RESTORE_LAST, {"<Control>R"});

        note_manager = new Jorts.NoteManager ();

        // sandbranch: no forced elementary GTK and icon themes. libadwaita follows the
        // desktop's style and its light/dark preference; the notes keep their own colours.

        /* Quit if all sticky notes are closed and preferences arent shown */
        window_removed.connect (check_if_quit);

        // build all the stylesheets
        var app_provider = new Gtk.CssProvider ();
        app_provider.load_from_resource (APP_PATH + "/Application.css");
        Gtk.StyleContext.add_provider_for_display (
            Gdk.Display.get_default (),
            app_provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 1
        );

        var theme_provider = new Gtk.CssProvider ();
        theme_provider.load_from_resource (APP_PATH + "/Themes.css");
        Gtk.StyleContext.add_provider_for_display (
            Gdk.Display.get_default (),
            theme_provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        );

        // sandbranch: a desktop-wide key to show or hide all notes, if one is bound
        shortcut = new Jorts.GlobalShortcut ();
        shortcut.activated.connect (() => note_manager.toggle_all ());
        shortcut.start.begin ();

        preferences = new Jorts.PreferenceWindow (this);
        // sandbranch: note positions for the fastis-positions GNOME Shell extension. Exported
        // before any note opens, because the extension asks as soon as a window appears.
        positions = new Jorts.Positions ();
        if (get_dbus_connection () != null) {
            try {
                get_dbus_connection ().register_object (get_dbus_object_path () + Jorts.Positions.PATH_SUFFIX, positions);
            } catch (IOError e) {
                warning ("Cannot export note positions: %s", e.message);
            }
        }

        // sandbranch: started by GNOME Shell for a search (D-Bus activation runs
        // fastis --gapplication-service): load the notes, but show none until asked
        note_manager.init (ApplicationFlags.IS_SERVICE in flags);

        // sandbranch: Nextcloud Notes sync (does nothing until an account is set)
        sync = new Jorts.NextcloudSync ();

        // sandbranch: tray icon (show/hide all, new note, recent notes)
        if (get_dbus_connection () != null) {
            tray_icon = new Jorts.TrayIcon (get_dbus_connection ());
        }
#if DEVEL
        action_show_preferences ();
#endif
    }

    /**
     * sandbranch: the Activities search provider, exported when the app takes its name on
     * D-Bus, so GNOME Shell finds it right away
     */
    public override bool dbus_register (DBusConnection connection, string object_path) throws Error {
        base.dbus_register (connection, object_path);
        connection.register_object (object_path + Jorts.SearchProvider.PATH_SUFFIX, new Jorts.SearchProvider ());
        return true;
    }

    protected override void activate () {
        debug ("Jorts, activate!");

        // sandbranch: Fästis is started for real after GNOME Shell started it quietly
        if (!started) {note_manager.show_held_back ();}
        if (new_note) {note_manager.create_note (); new_note = false;}

        // sandbranch: --toggle. On the first start the notes simply open as saved.
        else if (toggle) {
            if (started) {note_manager.toggle_all ();}
            toggle = false;
        }

        // sandbranch: launching Jorts again while every note is hidden brings them all back
        else if (started && note_manager.visible_count () == 0) {note_manager.show_all ();}
        started = true;

        if (show_pref) {action_show_preferences (); show_pref = false;}
    }

    private void action_show_preferences () {
        debug ("Showing preferences!");

        // Show all stickies same time as preferences
        // So user can see what UI changes do
        foreach (var window in note_manager.open_notes) {
            if (window.visible) {window.present ();}
        }

        preferences.show ();
        preferences.present ();
    }

    private void action_toggle_scribbly () {
        debug ("Toggling scribbly");
        settings.scribbly_mode_active = !settings.scribbly_mode_active;
    }

    private void action_toggle_actionbar () {
        debug ("Toggling actionbar");
        settings.hide_bar = !settings.hide_bar;
    }

    private void action_new_note () {
        note_manager.new_note ();
    }

    private void action_save_all () {
        note_manager.save_all ();
    }

    private void action_show_all () {
        note_manager.show_all ();
    }

    private void action_hide_all () {
        note_manager.hide_all ();
    }

    private void action_show_note (SimpleAction action, Variant? id) {
        foreach (unowned var note in note_manager.open_notes) {
            if (note.note_id == id.get_string ()) {
                note_manager.show_note (note);
                return;
            }
        }
    }

    /**
     * sandbranch: put a note in a group, "" for none. On D-Bus too (org.gtk.Actions), for
     * scripts and tests.
     */
    private void action_set_group (SimpleAction action, Variant? param) {
        string id, group;
        param.get ("(ss)", out id, out group);
        foreach (unowned var note in note_manager.open_notes) {
            if (note.note_id == id) {
                note_manager.set_group (note, group);
                return;
            }
        }
    }

    private void action_restore_last () {
        note_manager.restore_last_deleted ();
    }

    private void on_quit () {
        note_manager.immediately_save ();
        quit ();
    }

    // checked upon window closing to make sure we do not linger in the background
    public void check_if_quit () {
        debug ("Windows open: %s".printf (get_windows ().length ().to_string ()));

        // Preferences window always there, hidden
        if (get_windows ().length () == 1) {
            debug ("No sticky note open, quitting");
            on_quit ();
        }
    }

    public override int command_line (ApplicationCommandLine command_line) {
        debug ("Parsing commandline arguments");

        OptionEntry[] cmd_option_entries = {
            {"new-note", 'n', OptionFlags.NONE, OptionArg.NONE, ref new_note, _("Create a new note"), null},
            {"preferences", 'p', OptionFlags.NONE, OptionArg.NONE, ref show_pref, _("Show preferences"), null},
            // sandbranch: for a keyboard shortcut (GNOME Settings, Keyboard, Custom Shortcuts)
            {"toggle", 't', OptionFlags.NONE, OptionArg.NONE, ref toggle, _("Show all notes, or hide them if any is showing"), null}
        };

        // We have to make an extra copy of the array, since .parse assumes
        // that it can remove strings from the array without freeing them.
        string[] args = command_line.get_arguments ();
        string[] _args = new string[args.length];
        for (int i = 0; i < args.length; i++) {
            _args[i] = args[i];
        }

        try {
            var ctx = new OptionContext ();
            ctx.set_help_enabled (true);
            ctx.add_main_entries (cmd_option_entries, null);
            unowned string[] tmp = _args;
            ctx.parse (ref tmp);

        } catch (OptionError e) {
            command_line.print ("error: %s\n", e.message);
            return 0;
        }

        activate ();
        return 0;
    }
}
