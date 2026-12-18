/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: one desktop-wide shortcut that shows or hides all notes, through the
 * GlobalShortcuts portal (GNOME 48 and later, KDE). Fästis is not a Flatpak, so it first
 * tells the portal who it is (host Registry), on a D-Bus connection of its own. At start it only looks whether a key is
 * already bound; choosing one (Preferences) opens the desktop's own dialog.
 *
 * Without the portal, "fastis --toggle" on a custom shortcut does the same.
 */
public class Jorts.GlobalShortcut : Object {

    const string PORTAL = "org.freedesktop.portal.Desktop";
    const string PORTAL_PATH = "/org/freedesktop/portal/desktop";
    const string IFACE = "org.freedesktop.portal.GlobalShortcuts";
    const string REQUEST = "org.freedesktop.portal.Request";
    public const string SHORTCUT_ID = "toggle-notes";

    private DBusConnection? bus = null;
    private string? session = null;
    private uint token_count = 0;

    /**
     * The key bound to show and hide all notes, as the desktop describes it ("Super+N"),
     * or null while none is
     */
    public string? trigger {get; private set; default = null;}

    /**
     * Whether the desktop offers the portal at all
     */
    public bool available {get; private set; default = false;}

    public signal void activated ();

    public async void start () {
        // A connection of our own: the portal ties a connection to an app id at its first
        // portal call, and GTK has made calls on the shared one already (as nobody)
        try {
            var address = BusType.SESSION.get_address_sync ();
            bus = yield new DBusConnection.for_address (address,
                DBusConnectionFlags.AUTHENTICATION_CLIENT | DBusConnectionFlags.MESSAGE_BUS_CONNECTION);
        } catch (Error e) {
            debug ("Global shortcut: no session bus: %s", e.message);
            return;
        }
        try {
            yield bus.call (PORTAL, PORTAL_PATH, "org.freedesktop.host.portal.Registry", "Register",
                new Variant.tuple ({new Variant.string (APP_ID), empty_dict ()}), null, DBusCallFlags.NONE, 2000, null);
        } catch (Error e) {
            debug ("Global shortcut: no portal registry: %s", e.message);
            // Older portals: carry on, they may know us from the desktop file anyway
        }
        if (bus == null) {return;}

        try {
            var results = yield request ("CreateSession", (token) => {
                var o = new VariantBuilder (new VariantType ("a{sv}"));
                o.add ("{sv}", "session_handle_token", new Variant.string ("fastis"));
                o.add ("{sv}", "handle_token", new Variant.string (token));
                return new Variant.tuple ({o.end ()});
            });
            if (results == null) {return;}
            var handle = results.lookup_value ("session_handle", null);
            if (handle == null) {return;}
            session = handle.is_of_type (VariantType.OBJECT_PATH) || handle.is_of_type (VariantType.STRING)
                ? handle.get_string () : null;
            if (session == null) {return;}
            available = true;
            debug ("Global shortcut: session %s", session);

            bus.signal_subscribe (PORTAL, IFACE, "Activated", PORTAL_PATH, null, DBusSignalFlags.NONE,
                (conn, sender, path, iface, name, parameters) => {
                    var session_handle = parameters.get_child_value (0).get_string ();
                    var id = parameters.get_child_value (1).get_string ();
                    if (session_handle == session && id == SHORTCUT_ID) {activated ();}
                });
            bus.signal_subscribe (PORTAL, IFACE, "ShortcutsChanged", PORTAL_PATH, null, DBusSignalFlags.NONE,
                (conn, sender, path, iface, name, parameters) => {
                    read_trigger (parameters.get_child_value (1));
                });

            var listed = yield request ("ListShortcuts", (token) => {
                var o = new VariantBuilder (new VariantType ("a{sv}"));
                o.add ("{sv}", "handle_token", new Variant.string (token));
                return new Variant.tuple ({new Variant.object_path (session), o.end ()});
            });
            if (listed != null) {
                var shortcuts = listed.lookup_value ("shortcuts", null);
                if (shortcuts != null) {read_trigger (shortcuts);}
            }
        } catch (Error e) {
            debug ("Global shortcut: %s", e.message);
        }
    }

    /**
     * Asks the desktop to bind the shortcut; it shows its own dialog to pick the key
     */
    public async void choose (string parent_window = "") {
        if (session == null) {return;}
        try {
            var results = yield request ("BindShortcuts", (token) => {
                var props = new VariantBuilder (new VariantType ("a{sv}"));
                props.add ("{sv}", "description", new Variant.string (_("Show or hide all sticky notes")));
                props.add ("{sv}", "preferred_trigger", new Variant.string ("<Super>s"));
                var list = new VariantBuilder (new VariantType ("a(sa{sv})"));
                list.add_value (new Variant.tuple ({new Variant.string (SHORTCUT_ID), props.end ()}));
                var o = new VariantBuilder (new VariantType ("a{sv}"));
                o.add ("{sv}", "handle_token", new Variant.string (token));
                return new Variant.tuple ({new Variant.object_path (session), list.end (),
                                           new Variant.string (parent_window), o.end ()});
            });
            if (results != null) {
                var shortcuts = results.lookup_value ("shortcuts", null);
                if (shortcuts != null) {read_trigger (shortcuts);}
            }
        } catch (Error e) {
            warning ("Global shortcut: %s", e.message);
        }
    }

    private void read_trigger (Variant shortcuts) {
        debug ("Global shortcut: bound %s", shortcuts.print (false));
        string? found = null;
        foreach (var item in shortcuts) {
            var id = item.get_child_value (0).get_string ();
            var props = item.get_child_value (1);
            if (id != SHORTCUT_ID) {continue;}
            var desc = props.lookup_value ("trigger_description", VariantType.STRING);
            found = desc != null ? desc.get_string () : "";
        }
        trigger = (found != null && found != "") ? found : null;
    }

    public delegate Variant MakeArgs (string token);

    private static Variant empty_dict () {
        return new Variant.array (new VariantType ("{sv}"), {});
    }

    /**
     * A portal call that answers with a Request object: subscribe to its Response first,
     * then call, then wait. Returns the results, or null if cancelled or refused.
     */
    private async Variant? request (string method, MakeArgs make_args) throws Error {
        var token = "fastis%u_%u".printf ((uint) Posix.getpid (), ++token_count);
        var sender = bus.unique_name.substring (1).replace (".", "_");
        var path = "%s/request/%s/%s".printf (PORTAL_PATH, sender, token);

        Variant? results = null;
        bool done = false;
        bool waiting = false;
        var id = bus.signal_subscribe (PORTAL, REQUEST, "Response", path, null, DBusSignalFlags.NONE,
            (conn, s, p, i, n, parameters) => {
                var response = parameters.get_child_value (0).get_uint32 ();
                results = response == 0 ? parameters.get_child_value (1) : null;
                done = true;
                // Resume only once the method is really waiting for the answer
                if (waiting) {Idle.add (request.callback);}
            });
        try {
            debug ("Global shortcut: %s, answer at %s", method, path);
            yield bus.call (PORTAL, PORTAL_PATH, IFACE, method, make_args (token), null,
                            DBusCallFlags.NONE, -1, null);
            if (!done) {
                waiting = true;
                yield;
            }
        } finally {
            bus.signal_unsubscribe (id);
        }
        return results;
    }
}
