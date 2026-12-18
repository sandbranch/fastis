/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

 // vala-lint=skip-file

/**
 * An object used to package all data conveniently as needed.
 */
public class Jorts.NoteData {

    // Will determine properties (or lack thereof) for any new note
    public static Jorts.Themes latest_theme = DEFAULT_THEME;
    public static int latest_zoom = DEFAULT_ZOOM;
    public static bool latest_mono = DEFAULT_MONO;

    public string id;           // sandbranch: stable id, names the note's .md file
    public string title;
    public Jorts.Themes theme;
    public string content;
    public bool monospace;
    public int zoom;
    public int width;
    public int height;
    public bool hidden;         // sandbranch: closed (hidden) but kept, not deleted
    public int64 last_active;   // sandbranch: unix time the note was last focused or edited
    // sandbranch: Nextcloud Notes sync. nc_id 0 = not on the server yet. nc_base and
    // nc_title_base are the text and title as last synced, to tell local from remote edits.
    public int64 nc_id;
    public string nc_etag;
    public string nc_base;
    public string nc_title_base;
    public bool locked;         // sandbranch: read-only until unlocked (this computer only)
    public bool nc_readonly;    // sandbranch: shared on Nextcloud without edit rights
    public bool pinned;         // sandbranch: on top and on every workspace (the extension)
    public int64 remind_at;     // sandbranch: unix time of a reminder, 0 for none (this computer)
    public string group;        // sandbranch: "" for none; on Nextcloud a subcategory
    public string nc_group_base; // sandbranch: the group as last synced
    public int x;               // sandbranch: last position on screen, -1 if unknown. Set and
    public int y;               // applied by the fastis-positions GNOME Shell extension

    // The standard constructor only does random
    public NoteData () {
        id = Uuid.string_random ();
        title = Jorts.Utils.random_title ();
        theme = DEFAULT_THEME;
        content = "";
        monospace = latest_mono;
        zoom = latest_zoom;
        width = DEFAULT_WIDTH;
        height = DEFAULT_HEIGHT;
        hidden = false;
        last_active = GLib.get_real_time () / 1000000;
        x = -1;
        y = -1;
        locked = false;
        nc_readonly = false;
        pinned = false;
        remind_at = 0;
        group = "";
        nc_group_base = "";
        nc_id = 0;
        nc_etag = "";
        nc_base = "";
        nc_title_base = "";
    }    

    /**
     * Parse a {@link Json.Object} node to create an associated {@link Jorts.NoteData} object
     */
    public NoteData.from_json (Json.Object node) {
        // Translators: "Forgot title!" is optional. It never happened for me when testing, and may appear only if users tampered with the savefile
        id          = node.get_string_member_with_default ("id", Uuid.string_random ());
        title       = node.get_string_member_with_default ("title", (_("Forgot title!")));
        theme       = (Jorts.Themes)node.get_int_member_with_default ("color", DEFAULT_THEME);
        content     = node.get_string_member_with_default ("content", "");
        monospace   = node.get_boolean_member_with_default ("monospace", DEFAULT_MONO);
        zoom        = (int)node.get_int_member_with_default ("zoom", DEFAULT_ZOOM);

        // Make sure the values are nothing crazy
        if (zoom < ZOOM_MIN)        { zoom = ZOOM_MIN;}
        else if (zoom > ZOOM_MAX)   { zoom = ZOOM_MAX;}

        width       = (int)node.get_int_member_with_default ("width", DEFAULT_WIDTH);
        height      = (int)node.get_int_member_with_default ("height", DEFAULT_HEIGHT);
        hidden      = node.get_boolean_member_with_default ("hidden", false);
        last_active = node.get_int_member_with_default ("last_active", 0);
        x           = (int)node.get_int_member_with_default ("x", -1);
        y           = (int)node.get_int_member_with_default ("y", -1);
        nc_id       = node.get_int_member_with_default ("nc_id", 0);
        nc_etag     = node.get_string_member_with_default ("nc_etag", "");
        nc_base     = node.get_string_member_with_default ("nc_base", "");
        nc_title_base = node.get_string_member_with_default ("nc_title_base", "");
        locked      = node.get_boolean_member_with_default ("locked", false);
        nc_readonly = node.get_boolean_member_with_default ("nc_readonly", false);
        pinned      = node.get_boolean_member_with_default ("pinned", false);
        remind_at   = node.get_int_member_with_default ("remind_at", 0);
        group       = node.get_string_member_with_default ("group", "");
        nc_group_base = node.get_string_member_with_default ("nc_group_base", "");
    }

    /**
     * Used for storing NoteData inside disk storage
     */
    public Json.Object to_json () {
        var builder = new Json.Builder ();

        // Lets fkin gooo
        builder.begin_object ();
        builder.set_member_name ("id");
        builder.add_string_value (id);
        builder.set_member_name ("title");
        builder.add_string_value (title);
        builder.set_member_name ("color");
        builder.add_int_value (theme);
        builder.set_member_name ("content");
        builder.add_string_value (content);
        builder.set_member_name ("monospace");
        builder.add_boolean_value (monospace);
        builder.set_member_name ("zoom");
        builder.add_int_value (zoom);
        builder.set_member_name ("width");
        builder.add_int_value (width);
        builder.set_member_name ("height");
        builder.add_int_value (height);
        builder.set_member_name ("hidden");
        builder.add_boolean_value (hidden);
        builder.set_member_name ("last_active");
        builder.add_int_value (last_active);
        builder.set_member_name ("x");
        builder.add_int_value (x);
        builder.set_member_name ("y");
        builder.add_int_value (y);
        builder.set_member_name ("nc_id");
        builder.add_int_value (nc_id);
        builder.set_member_name ("nc_etag");
        builder.add_string_value (nc_etag);
        builder.set_member_name ("nc_base");
        builder.add_string_value (nc_base);
        builder.set_member_name ("nc_title_base");
        builder.add_string_value (nc_title_base);
        builder.set_member_name ("locked");
        builder.add_boolean_value (locked);
        builder.set_member_name ("nc_readonly");
        builder.add_boolean_value (nc_readonly);
        builder.set_member_name ("pinned");
        builder.add_boolean_value (pinned);
        builder.set_member_name ("remind_at");
        builder.add_int_value (remind_at);
        builder.set_member_name ("group");
        builder.add_string_value (group);
        builder.set_member_name ("nc_group_base");
        builder.add_string_value (nc_group_base);
        builder.end_object ();

        return builder.get_root ().get_object ();
    }
}
