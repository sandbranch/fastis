/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: two-way sync of sticky notes with Nextcloud Notes (API v1).
 *
 * The notes in one Nextcloud category (default "Stickies") are the stickies. Each sticky
 * remembers its Nextcloud id, the server's etag, and its text and title as last synced
 * (nc_base, nc_title_base), so a sync round can tell who changed what:
 *
 *   changed only on the server   take the server's version
 *   changed only here            upload it (PUT with If-Match: etag)
 *   changed on both sides        keep ours and upload it; the server's version becomes a
 *                                separate "(conflict)" sticky, so nothing is lost
 *   new on the server            a new sticky
 *   new here                     created on the server, in the category
 *   gone from the server         removed here, unless edited since the last sync (then
 *                                uploaded again)
 *   deleted here                 deleted on the server (remembered while offline)
 *
 * A note's group is a subcategory: group "Work" is category "Stickies/Work". Each round
 * reads the list of all notes without their text, keeps the category and its
 * subcategories, and fetches the text only of notes whose etag changed (the etag covers
 * every attribute, category included). So only the stickies' text is ever read, and
 * only the category's notes are written.
 *
 * Colour, size, position and hidden stay on this computer.
 *
 * The app password lives in the keyring (libsecret). FASTIS_NC_PASSWORD overrides it, for
 * tests without a keyring.
 */
public class Jorts.NextcloudSync : Object {

    const string API = "/index.php/apps/notes/api/v1";
    const uint PERIOD_SECONDS = 60;
    const uint PUSH_DELAY_MS = 3000;
    const string STATE_FILE = "sync.json";

    public const string KEY_SERVER = "nc-server";
    public const string KEY_USER = "nc-user";
    public const string KEY_CATEGORY = "nc-category";

    /**
     * Something the tray and preferences show changed: last sync time or error
     */
    public signal void status_changed ();

    public int64 last_sync { get; private set; default = 0; }   // unix time, 0 = never
    public string? last_error { get; private set; default = null; }
    public bool busy { get; private set; default = false; }

    private Soup.Session session;
    private bool again = false;
    private bool own_save = false;  // saves made by sync itself must not start another sync
    private uint push_id = 0;
    private string list_etag = "";
    private Gee.HashSet<string> pending_deletes;   // Nextcloud note ids, as text
    private string state_path;

    private static Secret.Schema? _schema = null;
    private static unowned Secret.Schema schema () {
        if (_schema == null) {
            _schema = new Secret.Schema (APP_ID + ".Nextcloud", Secret.SchemaFlags.NONE,
                "server", Secret.SchemaAttributeType.STRING,
                "user", Secret.SchemaAttributeType.STRING);
        }
        return _schema;
    }

    public NextcloudSync () {
        session = new Soup.Session () {
            user_agent = "Fastis/" + APP_VERSION,
            timeout = 30
        };
        pending_deletes = new Gee.HashSet<string> ();
        state_path = Path.build_filename (Environment.get_user_data_dir (), APP_ID, STATE_FILE);
        load_state ();

        var manager = Application.note_manager;
        manager.saved.connect (queue_push);
        manager.deleted_from_server.connect ((id) => {
            pending_deletes.add (id.to_string ());
            save_state ();
            queue_push ();
        });

        Timeout.add_seconds (PERIOD_SECONDS, () => {
            sync.begin ();
            return Source.CONTINUE;
        });
        Idle.add (() => {sync.begin (); return Source.REMOVE;});
    }

    /* ------------------------------------------------------------------ */
    /* Account                                                             */
    /* ------------------------------------------------------------------ */

    public static string server () {
        var s = Application.settings.get_string (KEY_SERVER).strip ();
        while (s.has_suffix ("/")) {s = s.substring (0, s.length - 1);}
        if (s != "" && !s.has_prefix ("http://") && !s.has_prefix ("https://")) {
            s = "https://" + s;
        }
        return s;
    }

    public static string user () {
        return Application.settings.get_string (KEY_USER).strip ();
    }

    public static string category () {
        var c = Application.settings.get_string (KEY_CATEGORY).strip ();
        return c == "" ? "Stickies" : c;
    }

    /**
     * The Nextcloud category of a note in `group` ("" for none)
     */
    public static string category_of_group (string group) {
        var g = normal_group (group);
        return g == "" ? category () : category () + "/" + g;
    }

    /**
     * The group of a note in Nextcloud category `cat`, or null if it is no sticky
     */
    public static string? group_of_category (string cat) {
        var base_cat = category ();
        if (cat == base_cat) {return "";}
        if (cat.has_prefix (base_cat + "/")) {return normal_group (cat.substring (base_cat.length + 1));}
        return null;
    }

    /**
     * A group name the way the server stores it: parts between slashes trimmed, empty
     * parts dropped
     */
    public static string normal_group (string group) {
        string[] parts = {};
        foreach (var part in group.split ("/")) {
            var p = part.strip ();
            if (p != "") {parts += p;}
        }
        return string.joinv ("/", parts);
    }

    public static string? password () {
        var env = Environment.get_variable ("FASTIS_NC_PASSWORD");
        if (env != null && env != "") {return env;}
        if (server () == "" || user () == "") {return null;}
        try {
            return Secret.password_lookup_sync (schema (), null, "server", server (), "user", user ());
        } catch (Error e) {
            warning ("Keyring: %s", e.message);
            return null;
        }
    }

    public static void store_password (string password) throws Error {
        Secret.password_store_sync (schema (), Secret.COLLECTION_DEFAULT,
            "%s Nextcloud (%s)".printf (NICENAME, server ()), password, null,
            "server", server (), "user", user ());
    }

    public static void forget_password () {
        try {
            Secret.password_clear_sync (schema (), null, "server", server (), "user", user ());
        } catch (Error e) {}
    }

    public bool configured () {
        return server () != "" && user () != "" && password () != null;
    }

    /**
     * Checks the account: logs in and asks for the Notes app's API versions.
     * Returns null when it works, or what went wrong.
     */
    public async string? test_connection () {
        if (!configured ()) {return _("Server, user and app password are needed");}
        try {
            var msg = request ("GET", server () + "/ocs/v2.php/cloud/capabilities?format=json", null);
            msg.request_headers.append ("OCS-APIRequest", "true");
            var bytes = yield send (msg);
            if (msg.status_code == 401) {return _("The server refused the user name or app password");}
            if (msg.status_code != 200) {return _("The server answered %u").printf (msg.status_code);}
            var parser = new Json.Parser ();
            parser.load_from_data ((string) bytes.get_data (), (ssize_t) bytes.get_size ());
            var caps = parser.get_root ().get_object ().get_object_member ("ocs")
                .get_object_member ("data").get_object_member ("capabilities");
            if (!caps.has_member ("notes")) {return _("The Notes app is not installed on this server");}
            foreach (var v in caps.get_object_member ("notes").get_array_member ("api_version").get_elements ()) {
                if (v.get_string ().has_prefix ("1.")) {return null;}
            }
            return _("This Notes app has no API version 1");
        } catch (Error e) {
            return e.message;
        }
    }

    /* ------------------------------------------------------------------ */
    /* Sync                                                                */
    /* ------------------------------------------------------------------ */

    private void queue_push () {
        if (own_save) {return;}
        if (push_id != 0) {Source.remove (push_id);}
        push_id = Timeout.add (PUSH_DELAY_MS, () => {
            push_id = 0;
            sync.begin ();
            return Source.REMOVE;
        });
    }

    public void sync_now () {
        sync.begin ();
    }

    private class Remote {
        public int64 id;
        public string etag;
        public string title;
        public string content;
        public string category;
        public bool readonly;

        public Remote.from_json (Json.Object o) {
            readonly = o.get_boolean_member_with_default ("readonly", false);
            category = o.get_string_member_with_default ("category", "");
            id = o.get_int_member ("id");
            etag = o.get_string_member_with_default ("etag", "");
            title = o.get_string_member_with_default ("title", "");
            content = o.get_string_member_with_default ("content", "");
        }
    }

    public async void sync () {
        if (busy) {again = true; return;}
        if (!configured ()) {return;}
        busy = true;
        status_changed ();

        try {
            yield sync_round ();
            last_error = null;
            last_sync = GLib.get_real_time () / 1000000;
        } catch (Error e) {
            last_error = e.message;
            debug ("Sync failed: %s", e.message);
        }

        busy = false;
        status_changed ();
        if (again) {
            again = false;
            sync.begin ();
        }
    }

    private async void sync_round () throws Error {
        var manager = Application.note_manager;

        // Deletions made here, also while offline
        foreach (var id in pending_deletes.to_array ()) {
            var msg = request ("DELETE", notes_url ("/" + id), null);
            yield send (msg);
            // 403: shared read-only, not ours to delete; it was only taken off this computer
            if (msg.status_code == 200 || msg.status_code == 404 || msg.status_code == 403) {
                pending_deletes.remove (id);
            } else {
                throw new IOError.FAILED (_("Deleting a note on the server failed (%u)"), msg.status_code);
            }
        }
        save_state ();

        // All notes, without their text; 304 means nothing changed on the server. The
        // server's category filter matches one category exactly, so it would miss the
        // groups (subcategories).
        var list = request ("GET", notes_url ("?exclude=content"), null);
        if (list_etag != "") {list.request_headers.append ("If-None-Match", list_etag);}
        var list_bytes = yield send (list);
        check (list, _("Reading notes"));

        Gee.HashMap<string, Remote>? remote = null;     // by Nextcloud id, as text
        if (list.status_code != 304) {
            var known = new Gee.HashMap<string, string> ();     // etags of our notes
            foreach (unowned var note in manager.open_notes) {
                if (note.nc_id > 0) {known[note.nc_id.to_string ()] = note.nc_etag;}
            }
            remote = new Gee.HashMap<string, Remote> ();
            foreach (var element in parse_array (list_bytes).get_elements ()) {
                var r = new Remote.from_json (element.get_object ());
                if (group_of_category (r.category) == null) {continue;}
                var key = r.id.to_string ();
                // Changed or new: the whole note, from its own page (which also tells
                // read-only shares right)
                if (!known.has_key (key) || known[key] != r.etag) {
                    var single = yield fetch (r.id);
                    if (single == null || group_of_category (single.category) == null) {continue;}
                    r = single;
                } else {
                    r.content = null;   // unchanged: never compared
                }
                remote[key] = r;
            }
        }

        var matched = new Gee.HashSet<string> ();
        var notes = new Gee.ArrayList<unowned StickyNoteWindow> ();
        notes.add_all (manager.open_notes);

        foreach (unowned var note in notes) {
            if (!manager.open_notes.contains (note)) {continue;}
            var content = note.note_content;
            var title = note.note_title;
            var group = normal_group (note.note_group);

            if (note.nc_id == 0) {
                // Untouched welcome notes stay on this computer
                if (Welcome.is_untouched (title, content)) {continue;}
                yield create_remote (note, title, content);
                // Pictures need the note's id on the server: up they go now, and the
                // links that point to them go up right after
                if (yield upload_pictures (note)) {
                    yield update_remote (note, note.note_title, note.note_content);
                }
                continue;
            }

            if (yield upload_pictures (note)) {content = note.note_content;}

            Remote? r = remote != null ? remote[note.nc_id.to_string ()] : null;
            if (r != null) {matched.add (note.nc_id.to_string ());}
            bool local_changed = content != note.nc_base || title != note.nc_title_base
                                 || group != note.nc_group_base;

            if (remote != null && r == null) {
                // Gone from the server
                if (local_changed) {
                    note.nc_id = 0;
                    yield create_remote (note, title, content);
                } else {
                    manager.delete_note (note, false);
                }
                continue;
            }

            // Notes 6.1 lists a note shared read-only as writable; only its own page is
            // right. So the list may only lock a note, and a locked one is asked directly.
            if (r != null && r.readonly) {
                note.nc_readonly = true;
            } else if (r != null && note.nc_readonly) {
                var single = yield fetch (note.nc_id);
                if (single != null) {note.nc_readonly = single.readonly;}
            }
            bool remote_changed = r != null && r.etag != note.nc_etag;

            if (remote_changed && !local_changed) {
                apply_remote (note, r);
            } else if (local_changed && !remote_changed) {
                yield update_remote (note, title, content);
            } else if (local_changed && remote_changed) {
                if (r.content == content && r.title == title && group_of_category (r.category) == group) {
                    mark_synced (note, r.etag, title, content, group);
                } else {
                    yield keep_both (note, r, title, content);
                }
            }
        }

        // New on the server
        if (remote != null) {
            foreach (var r in remote.values) {
                if (matched.contains (r.id.to_string ())) {continue;}
                bool known = false;
                foreach (unowned var note in manager.open_notes) {
                    if (note.nc_id == r.id) {known = true; break;}
                }
                if (known) {continue;}
                var data = new NoteData ();
                data.title = r.title;
                data.content = r.content;
                data.nc_id = r.id;
                data.nc_etag = r.etag;
                data.nc_base = r.content;
                data.nc_title_base = r.title;
                data.group = group_of_category (r.category) ?? "";
                data.nc_group_base = data.group;
                data.nc_readonly = r.readonly;     // r is the note's own page
                manager.create_note (data);
            }
            var etag = list.response_headers.get_one ("ETag");
            list_etag = etag ?? "";
        }

        yield download_pictures ();

        own_save = true;
        manager.immediately_save ();
        own_save = false;
        save_state ();
    }

    private async void create_remote (StickyNoteWindow note, string title, string content) throws Error {
        var body = new Json.Object ();
        body.set_string_member ("title", title);
        body.set_string_member ("content", content);
        body.set_string_member ("category", category_of_group (note.note_group));
        var msg = request ("POST", notes_url (""), body);
        var bytes = yield send (msg);
        check (msg, _("Creating a note"));
        var r = new Remote.from_json (parse_object (bytes));
        note.nc_id = r.id;
        // The server may adjust the title, for example to keep file names unique
        if (r.title != title) {note.note_title = r.title;}
        mark_synced (note, r.etag, r.title, content, group_of_category (r.category) ?? "");
        list_etag = "";
    }

    /* ------------------------------------------------------------------ */
    /* Pictures (Notes API 1.4 attachments)                                */
    /* ------------------------------------------------------------------ */

    // Pictures the server would not give or take: not asked again until Fästis restarts
    private Gee.HashSet<string> failed_pictures = new Gee.HashSet<string> ();

    /**
     * Uploads the pictures added here to the note's attachment folder on Nextcloud and
     * points their links there. True if a link changed.
     */
    private async bool upload_pictures (StickyNoteWindow note) {
        if (note.nc_id == 0 || note.nc_readonly) {return false;}
        var changed = false;
        foreach (var link in Attachments.links_in (note.note_content)) {
            if (!Attachments.is_local (link) || failed_pictures.contains (link)) {continue;}
            var path = Attachments.file_of (link);
            if (path == null || !FileUtils.test (path, FileTest.IS_REGULAR)) {continue;}
            try {
                uint8[] data;
                FileUtils.get_data (path, out data);
                bool uncertain;
                var type = ContentType.get_mime_type (ContentType.guess (path, data, out uncertain)) ?? "application/octet-stream";
                var multipart = new Soup.Multipart ("multipart/form-data");
                multipart.append_form_file ("file", Path.get_basename (path), type, new Bytes (data));
                var msg = request ("POST", server () + API + "/attachment/%lld".printf (note.nc_id), null);
                Bytes body;
                multipart.to_message (msg.request_headers, out body);
                msg.set_request_body_from_bytes (null, body);
                var bytes = yield send (msg);
                if (msg.status_code != 200) {
                    warning ("Picture %s not uploaded: the server answered %u", link, msg.status_code);
                    if (msg.status_code >= 400 && msg.status_code < 500) {failed_pictures.add (link);}
                    continue;
                }
                var filename = parse_object (bytes).get_string_member_with_default ("filename", "");
                if (filename == "") {continue;}
                var new_link = Attachments.to_link (filename);
                Attachments.store (new_link, new Bytes (data));
                note.replace_link (link, new_link);
                changed = true;
            } catch (Error e) {
                warning ("Picture %s not uploaded: %s", link, e.message);
            }
        }
        return changed;
    }

    /**
     * Fetches the pictures of synced notes that are not on this computer yet
     */
    private async void download_pictures () {
        var notes = new Gee.ArrayList<unowned StickyNoteWindow> ();
        notes.add_all (Application.note_manager.open_notes);
        foreach (unowned var note in notes) {
            if (note.nc_id == 0) {continue;}
            foreach (var link in Attachments.links_in (note.note_content)) {
                if (Attachments.is_local (link) || failed_pictures.contains (link)) {continue;}
                var file = Attachments.file_of (link);
                var path = Attachments.relative_path (link);
                if (file == null || FileUtils.test (file, FileTest.EXISTS)) {continue;}
                try {
                    var msg = request ("GET", server () + API + "/attachment/%lld?path=%s".printf (
                        note.nc_id, Uri.escape_string (path, null, true)), null);
                    var bytes = yield send (msg);
                    if (msg.status_code != 200) {
                        failed_pictures.add (link);
                        continue;
                    }
                    Attachments.store (link, bytes);
                } catch (Error e) {
                    warning ("Picture %s not downloaded: %s", link, e.message);
                }
            }
        }
    }

    private async void update_remote (StickyNoteWindow note, string title, string content, bool retried = false) throws Error {
        var body = new Json.Object ();
        body.set_string_member ("title", title);
        body.set_string_member ("content", content);
        body.set_string_member ("category", category_of_group (note.note_group));
        var msg = request ("PUT", notes_url ("/%lld".printf (note.nc_id)), body);
        msg.request_headers.append ("If-Match", "\"%s\"".printf (note.nc_etag));
        var bytes = yield send (msg);

        if (msg.status_code == 412) {
            // Changed on the server meanwhile: the answer is the server's version. If its
            // text is still what we last synced, only the etag differed (a shared note's
            // etag in the list is not the one the server checks): try again with this one.
            var r = new Remote.from_json (parse_object (bytes));
            if (!retried && r.content == note.nc_base && r.title == note.nc_title_base
                && group_of_category (r.category) == note.nc_group_base) {
                note.nc_etag = r.etag;
                yield update_remote (note, title, content, true);
                return;
            }
            yield keep_both (note, r, title, content);
            return;
        }
        if (msg.status_code == 403) {
            // Shared with us read-only: what was typed here becomes a note of our own, and
            // this one shows the server's version again, locked
            var copy = new NoteData ();
            //TRANSLATORS: a note made from changes to a note shared with you read-only
            copy.title = _("%s (my copy)").printf (title);
            copy.content = content;
            copy.theme = note.note_theme;
            Application.note_manager.create_note (copy);
            note.nc_readonly = true;
            var server = yield fetch (note.nc_id);
            if (server != null) {apply_remote (note, server);}
            return;
        }
        if (msg.status_code == 404) {
            note.nc_id = 0;
            yield create_remote (note, title, content);
            return;
        }
        check (msg, _("Saving a note"));
        var r = new Remote.from_json (parse_object (bytes));
        if (r.title != title) {note.note_title = r.title;}
        mark_synced (note, r.etag, r.title, content, group_of_category (r.category) ?? "");
        list_etag = "";
    }

    /**
     * Both sides changed: the server's version becomes its own "(conflict)" sticky, ours is
     * uploaded over it. Both versions survive, here and on Nextcloud.
     */
    private async void keep_both (StickyNoteWindow note, Remote r, string title, string content) throws Error {
        var copy = new NoteData ();
        copy.title = _("%s (conflict)").printf (r.title);
        copy.content = r.content;
        copy.theme = note.note_theme;
        copy.group = group_of_category (r.category) ?? "";
        Application.note_manager.create_note (copy);

        note.nc_etag = r.etag;
        yield update_remote (note, title, content);
    }

    /**
     * One note, as the server has it, or null if it cannot be read
     */
    private async Remote? fetch (int64 id) throws Error {
        var msg = request ("GET", notes_url ("/%lld".printf (id)), null);
        var bytes = yield send (msg);
        if (msg.status_code != 200) {return null;}
        return new Remote.from_json (parse_object (bytes));
    }

    private void apply_remote (StickyNoteWindow note, Remote r) {
        if (note.note_title != r.title) {note.note_title = r.title;}
        if (note.note_content != r.content) {note.note_content = r.content;}
        var group = group_of_category (r.category) ?? "";
        if (note.note_group != group) {
            note.note_group = group;
            Application.note_manager.notes_changed ();
        }
        mark_synced (note, r.etag, r.title, r.content, group);
    }

    private void mark_synced (StickyNoteWindow note, string etag, string title, string content, string group) {
        note.nc_etag = etag;
        note.nc_base = content;
        note.nc_title_base = title;
        note.nc_group_base = group;
    }

    /* ------------------------------------------------------------------ */
    /* HTTP and state                                                      */
    /* ------------------------------------------------------------------ */

    private async Bytes send (Soup.Message msg) throws Error {
        var bytes = yield session.send_and_read_async (msg, Priority.DEFAULT, null);
        debug ("%s %s -> %u", msg.method, msg.uri.get_path (), msg.status_code);
        return bytes;
    }

    private string notes_url (string rest) {
        return server () + API + "/notes" + rest;
    }

    private Soup.Message request (string method, string url, Json.Object? body) {
        var msg = new Soup.Message (method, url);
        var auth = Base64.encode ("%s:%s".printf (user (), password () ?? "").data);
        msg.request_headers.append ("Authorization", "Basic " + auth);
        msg.request_headers.append ("Accept", "application/json");
        if (body != null) {
            var node = new Json.Node (Json.NodeType.OBJECT);
            node.set_object (body);
            var generator = new Json.Generator ();
            generator.set_root (node);
            msg.set_request_body_from_bytes ("application/json", new Bytes (generator.to_data (null).data));
        }
        return msg;
    }

    private void check (Soup.Message msg, string what) throws Error {
        var code = msg.status_code;
        if (code == 200 || code == 304) {return;}
        if (code == 0) {throw new IOError.NETWORK_UNREACHABLE (_("%s: no connection to the server"), what);}
        if (code == 401) {throw new IOError.PERMISSION_DENIED (_("%s: the server refused the app password"), what);}
        throw new IOError.FAILED (_("%s: the server answered %u"), what, code);
    }

    private Json.Array parse_array (Bytes bytes) throws Error {
        var parser = new Json.Parser ();
        parser.load_from_data ((string) bytes.get_data (), (ssize_t) bytes.get_size ());
        return parser.get_root ().get_array ();
    }

    private Json.Object parse_object (Bytes bytes) throws Error {
        var parser = new Json.Parser ();
        parser.load_from_data ((string) bytes.get_data (), (ssize_t) bytes.get_size ());
        return parser.get_root ().get_object ();
    }

    private void load_state () {
        try {
            var parser = new Json.Parser ();
            parser.load_from_file (state_path);
            var o = parser.get_root ().get_object ();
            foreach (var v in o.get_array_member ("pending_deletes").get_elements ()) {
                pending_deletes.add (v.get_int ().to_string ());
            }
        } catch (Error e) {}
    }

    private void save_state () {
        var o = new Json.Object ();
        var a = new Json.Array ();
        foreach (var id in pending_deletes) {a.add_int_element (int64.parse (id));}
        o.set_array_member ("pending_deletes", a);
        var node = new Json.Node (Json.NodeType.OBJECT);
        node.set_object (o);
        var generator = new Json.Generator ();
        generator.set_root (node);
        try {
            DirUtils.create_with_parents (Path.get_dirname (state_path), 0700);
            FileUtils.set_contents (state_path, generator.to_data (null));
        } catch (Error e) {
            warning ("Sync state: %s", e.message);
        }
    }
}
