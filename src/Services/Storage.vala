/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
 * Represents the storage file on-disk, handling proper path and taking care of potential migrations internally  
 * 
 * Used by the {@link Jorts.NoteManager}
 *
 * @param the name of the storage file
 */
public class Jorts.Storage : Object {

    /**
     * We define Storage as if it weren't only for Jorts. It just feels more "proper" to me
     */
    public string filename {get; construct;}

    private File datadir;
    private string storage_file_path;
    private File storage_file;

    // sandbranch: notes from Jorts (the .deb we built before the rename, and the Flatpak).
    // Copied, never moved, and only while Fästis has no notes of its own yet.
    private const string[] LEGACY_DATA = {".local/share/page.codeberg.elly_code.jorts",
                                          ".var/app/page.codeberg.elly_code.jorts/data"};

    public Storage (string filename) {
        Object (filename: filename);
    }

    construct {
        string path_data;
        if (is_sandboxed ()) {
            path_data = Environment.get_user_data_dir ();

        } else {
            path_data = GLib.Path.build_path (Path.DIR_SEPARATOR_S, Environment.get_user_data_dir (), APP_ID);
        }

        datadir = File.new_for_path (path_data);
        Attachments.base_dir = Path.build_filename (path_data, NOTES_DIR);   // sandbranch
        ensure_datadir ();

        storage_file_path = GLib.Path.build_path (Path.DIR_SEPARATOR_S, path_data, filename);
        debug ("\nAll your notes are safe at: %s\n", storage_file_path);
        storage_file = File.new_for_path (storage_file_path);

        migrate_old_storage ();
    }

    /**
     * Persistently check for the data directory and create if there is none 
     */
    private void ensure_datadir () {
        debug ("do we have a data directory?");
        if (datadir.query_exists ()) {
            debug ("Yes, nevermind");
            return;
        }

        try {
            datadir.make_directory_with_parents ();
            debug ("yes we do now");

        } catch (Error e) {
            warning ("Failed to prepare target data directory %s", e.message);
        }
    }

    /*
     * sandbranch: notes are Markdown files now.
     *
     *   <datadir>/notes/<id>.md     the text of each note, nothing else (what a Nextcloud
     *                               note's content is, so syncing only moves these files)
     *   <datadir>/state.json        everything else per note: id, title, colour, zoom,
     *                               size, position, hidden, last used
     *   <datadir>/notes/deleted/    deleted notes are moved here, never thrown away; with
 *                               <id>.json beside the text: title, colour and so on, and
 *                               when it was deleted (the tray's "Recently deleted")
     *
     * The old single saved_state.json (Jorts) is converted once and kept as
     * saved_state.json.jorts-backup.
     */
    private const string NOTES_DIR = "notes";
    private const string STATE_FILE = "state.json";
    private const string BACKUP_SUFFIX = ".jorts-backup";

    // What each note's .md file held when last read or written, to write only changes
    private Gee.HashMap<string, string> written = new Gee.HashMap<string, string> ();

    private string notes_path () {
        return Path.build_filename (datadir.get_path (), NOTES_DIR);
    }

    private string md_path (string id) {
        return Path.build_filename (notes_path (), id + ".md");
    }

    private string state_path () {
        return Path.build_filename (datadir.get_path (), STATE_FILE);
    }

    /**
     * Old list prefixes (" • ", " - ", " ~ ", " . ") become Markdown list items ("- ")
     */
    public static string to_markdown (string text) {
        try {
            var prefix = new Regex ("^(?: ?[•~] | [-.] )", RegexCompileFlags.MULTILINE);
            return prefix.replace (text, -1, 0, "- ");
        } catch (RegexError e) {
            return text;
        }
    }

    /**
     * Save every note: changed .md files, then state.json. A note missing from json_data
     * was deleted: its file moves to notes/deleted/.
     */
    public void save (Json.Array json_data) {
        ensure_datadir ();
        DirUtils.create_with_parents (notes_path (), 0700);

        var state = new Json.Array ();
        var seen = new Gee.HashSet<string> ();

        foreach (var element in json_data.get_elements ()) {
            var obj = element.get_object ();
            var id = obj.get_string_member_with_default ("id", "");
            if (id == "") {continue;}
            seen.add (id);

            var content = obj.get_string_member_with_default ("content", "");
            if (!written.has_key (id) || written[id] != content) {
                try {
                    FileUtils.set_contents (md_path (id), content);
                    written[id] = content;
                } catch (FileError e) {
                    warning ("Failed to save note %s: %s", id, e.message);
                }
            }

            var meta = new Json.Object ();
            foreach (unowned string member in obj.get_members ()) {
                if (member != "content") {
                    meta.set_member (member, obj.get_member (member).copy ());
                }
            }
            state.add_object_element (meta);
        }

        foreach (var id in written.keys.to_array ()) {
            if (seen.contains (id)) {continue;}
            var deleted_dir = Path.build_filename (notes_path (), "deleted");
            DirUtils.create_with_parents (deleted_dir, 0700);
            FileUtils.rename (md_path (id), Path.build_filename (deleted_dir, id + ".md"));
            written.unset (id);
        }

        try {
            var generator = new Json.Generator () {pretty = true};
            var node = new Json.Node (Json.NodeType.ARRAY);
            node.set_array (state);
            generator.set_root (node);
            FileUtils.set_contents (state_path (), generator.to_data (null));
        } catch (Error e) {
            warning ("Failed to save note state: %s", e.message);
        }
        debug ("%u notes saved", json_data.get_length ());
    }

    /**
     * Every note, as JSON objects with their text in "content". Converts Jorts'
     * saved_state.json the first time.
     */
    public Json.Array load () {
        if (!FileUtils.test (state_path (), FileTest.EXISTS) && storage_file.query_exists ()) {
            return convert_from_jorts ();
        }

        var array = new Json.Array ();
        try {
            var parser = new Json.Parser ();
            parser.load_from_mapped_file (state_path ());
            foreach (var element in parser.get_root ().get_array ().get_elements ()) {
                var obj = element.get_object ();
                var id = obj.get_string_member_with_default ("id", "");
                if (id == "") {continue;}
                string content = "";
                try {
                    FileUtils.get_contents (md_path (id), out content);
                } catch (FileError e) {
                    warning ("Note %s has no text file: %s", id, e.message);
                }
                written[id] = content;
                obj.set_string_member ("content", content);
                array.add_object_element (obj);
            }
        } catch (Error e) {
            if (FileUtils.test (state_path (), FileTest.EXISTS)) {
                warning ("Failed to load notes: %s", e.message);
            }
        }
        debug ("Loaded %u notes", array.get_length ());
        return array;
    }

    /* ---- sandbranch: recently deleted ---- */

    private string deleted_path () {
        return Path.build_filename (notes_path (), "deleted");
    }

    /**
     * Keeps what a deleted note looked like, beside its text in notes/deleted/. The text
     * itself is moved there by the next save.
     */
    public void trash (NoteData data) {
        DirUtils.create_with_parents (deleted_path (), 0700);
        var obj = data.to_json ();
        obj.remove_member ("content");
        obj.set_int_member ("deleted_at", GLib.get_real_time () / 1000000);
        try {
            var generator = new Json.Generator () {pretty = true};
            var node = new Json.Node (Json.NodeType.OBJECT);
            node.set_object (obj);
            generator.set_root (node);
            FileUtils.set_contents (Path.build_filename (deleted_path (), data.id + ".json"), generator.to_data (null));
        } catch (Error e) {
            warning ("Failed to keep deleted note %s: %s", data.id, e.message);
        }
    }

    /**
     * Deleted notes, newest first. Notes deleted before Fästis kept their details are
     * named by their first line and dated by their file.
     */
    public Gee.List<DeletedNote> list_deleted (int max) {
        var list = new Gee.ArrayList<DeletedNote> ();
        try {
            var dir = Dir.open (deleted_path ());
            string? name;
            while ((name = dir.read_name ()) != null) {
                if (!name.has_suffix (".md")) {continue;}
                var item = read_deleted (name.substring (0, name.length - 3));
                // An empty note has nothing worth bringing back
                if (item != null && item.data.content.strip () != "") {list.add (item);}
            }
        } catch (FileError e) {
            return list;   // nothing deleted yet
        }
        list.sort ((a, b) => a.deleted_at == b.deleted_at ? 0 : (a.deleted_at > b.deleted_at ? -1 : 1));
        if (max >= 0 && list.size > max) {
            return list.slice (0, max);
        }
        return list;
    }

    private DeletedNote? read_deleted (string id) {
        var md = Path.build_filename (deleted_path (), id + ".md");
        var json = Path.build_filename (deleted_path (), id + ".json");
        string content;
        try {
            FileUtils.get_contents (md, out content);
        } catch (FileError e) {
            return null;
        }

        var item = new DeletedNote ();
        NoteData? data = null;
        try {
            var parser = new Json.Parser ();
            parser.load_from_mapped_file (json);
            var obj = parser.get_root ().get_object ();
            data = new NoteData.from_json (obj);
            item.deleted_at = obj.get_int_member_with_default ("deleted_at", 0);
        } catch (Error e) {
            data = new NoteData ();
            data.title = first_line (content);
            try {
                var info = File.new_for_path (md).query_info (FileAttribute.TIME_MODIFIED, FileQueryInfoFlags.NONE);
                item.deleted_at = info.get_modification_date_time ().to_unix ();
            } catch (Error e2) {}
        }
        data.id = id;
        data.content = content;
        item.data = data;
        return item;
    }

    private static string first_line (string content) {
        foreach (var l in content.split ("\n")) {
            var t = l.strip ();
            while (t.has_prefix ("#")) {t = t.substring (1).strip ();}
            if (t != "") {
                return t.char_count () > 40 ? t.substring (0, t.index_of_nth_char (40)) + "…" : t;
            }
        }
        return _("Untitled note");
    }

    /**
     * Takes a deleted note back out of notes/deleted/, to be opened again
     */
    public NoteData? take_deleted (string id) {
        var item = read_deleted (id);
        if (item == null) {return null;}
        FileUtils.unlink (Path.build_filename (deleted_path (), id + ".md"));
        FileUtils.unlink (Path.build_filename (deleted_path (), id + ".json"));
        return item.data;
    }

    private Json.Array convert_from_jorts () {
        var array = new Json.Array ();
        try {
            var parser = new Json.Parser ();
            parser.load_from_mapped_file (storage_file_path);
            foreach (var element in parser.get_root ().get_array ().get_elements ()) {
                var obj = element.get_object ();
                if (!obj.has_member ("id")) {
                    obj.set_string_member ("id", Uuid.string_random ());
                }
                obj.set_string_member ("content", to_markdown (obj.get_string_member_with_default ("content", "")));
                array.add_object_element (obj);
            }
            save (array);
            FileUtils.rename (storage_file_path, storage_file_path + BACKUP_SUFFIX);
            message ("Converted %u notes to Markdown files in %s", array.get_length (), notes_path ());
        } catch (Error e) {
            warning ("Failed to convert old notes: %s", e.message);
        }
        return array;
    }

    /**
     * In unsandboxed setups we create our own subfolder to ensure everything is tidy
     *
     * We keep this as a function so we can extend it if needed
     */
    inline bool is_sandboxed () {
        return File.new_for_path ("/.flatpak-info").query_exists ();
    }

    /**
     * pull out of subfolder
     */
    public void migrate_old_storage () {
        if (storage_file.query_exists () || FileUtils.test (state_path (), FileTest.EXISTS)) {
            return;
        }
        foreach (unowned string legacy in LEGACY_DATA) {
            var old_file = File.new_for_path (Path.build_filename (Environment.get_home_dir (), legacy, filename));
            if (!old_file.query_exists ()) {continue;}
            try {
                old_file.copy (storage_file, FileCopyFlags.NONE);
                message ("Copied notes from %s", old_file.get_path ());
                return;
            } catch (Error e) {
                warning ("Could not copy notes from %s: %s", old_file.get_path (), e.message);
            }
        }
    }
}


/**
 * sandbranch: a note in notes/deleted/, for the tray's "Recently deleted"
 */
public class Jorts.DeletedNote : Object {
    public NoteData data;
    public int64 deleted_at;
}
