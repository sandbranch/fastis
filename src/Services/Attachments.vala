/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: pictures in notes. A note holds an ordinary Markdown image link,
 * ![](path), and the file lives beside the notes, at the same relative path as on
 * Nextcloud:
 *
 *  - .attachments.<Nextcloud id>/name.png  a picture that is on Nextcloud (the Notes
 *    app keeps each note's pictures in such a folder next to the note)
 *  - .local-images/name.png  a picture added here and not uploaded yet; the sync
 *    uploads it and rewrites the link to the Nextcloud path
 *
 * Paths are relative to the notes folder (on Nextcloud: to the note's category folder),
 * percent-encoded in the link so spaces and brackets do not break the Markdown.
 */
namespace Jorts.Attachments {

    public const string LOCAL_DIR = ".local-images";

    /** The notes folder; set by Storage */
    public string base_dir;

    /** A picture was added or downloaded: views show it */
    public class Notifier : Object {
        public signal void changed ();
    }
    private Notifier? notifier = null;
    public Notifier events () {
        if (notifier == null) {notifier = new Notifier ();}
        return notifier;
    }

    private Gee.HashMap<string, Gdk.Texture>? cache = null;

    private Regex? re_line = null;
    private Regex? re_any = null;

    /**
     * The link of a line that holds only a picture, or null
     */
    public string? image_on_line (string line) {
        try {
            if (re_line == null) {
                re_line = new Regex ("""^(\s*!\[)([^\]]*)(\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)\s*)$""");
            }
            MatchInfo m;
            if (re_line.match (line, 0, out m)) {return m.fetch (4);}
        } catch (RegexError e) {
            warning ("%s", e.message);
        }
        return null;
    }

    public enum Align {LEFT, CENTER, RIGHT}

    /**
     * A picture's size and place, kept in its description after "|", as Obsidian keeps
     * the width: ![description|300](link), ![description|300|center](link). Other apps
     * ignore the description while they show the picture.
     */
    private void parse (string alt, out string description, out int width, out Align align) {
        description = alt;
        width = 0;
        align = Align.LEFT;
        var parts = alt.split ("|");
        var keep = parts.length;
        // Options are the trailing parts: a number, left, center or right
        for (var i = parts.length - 1; i >= 1; i--) {
            var p = parts[i].strip ().down ();
            int64 n;
            if (int64.try_parse (p, out n) && n > 0 && n <= 10000 && width == 0) {
                width = (int) n;
            } else if (p == "center" || p == "centre") {
                align = Align.CENTER;
            } else if (p == "right") {
                align = Align.RIGHT;
            } else if (p == "left") {
                align = Align.LEFT;
            } else {
                break;
            }
            keep = i;
        }
        description = string.joinv ("|", parts[0:keep]);
    }

    /** The width set for a picture line, 0 when none */
    public int width_on_line (string line) {
        if (image_on_line (line) == null) {return 0;}
        MatchInfo m;
        re_line.match (line, 0, out m);
        string d;
        int w;
        Align a;
        parse (m.fetch (2), out d, out w, out a);
        return w;
    }

    public Align align_on_line (string line) {
        if (image_on_line (line) == null) {return Align.LEFT;}
        MatchInfo m;
        re_line.match (line, 0, out m);
        string d;
        int w;
        Align a;
        parse (m.fetch (2), out d, out w, out a);
        return a;
    }

    /**
     * The picture line with its width and place set. Width 0 and left leave them out.
     */
    public string with_options (string line, int width, Align align) {
        if (image_on_line (line) == null) {return line;}
        MatchInfo m;
        re_line.match (line, 0, out m);
        string alt;
        int w;
        Align a;
        parse (m.fetch (2), out alt, out w, out a);
        if (width > 0) {alt += "|%d".printf (width);}
        if (align == Align.CENTER) {alt += "|center";}
        if (align == Align.RIGHT) {alt += "|right";}
        return m.fetch (1) + alt + m.fetch (3);
    }

    public string with_width (string line, int width) {
        return with_options (line, width, align_on_line (line));
    }

    /**
     * Every picture link in a text, in order, each once
     */
    public string[] links_in (string text) {
        string[] found = {};
        try {
            if (re_any == null) {
                re_any = new Regex ("""!\[[^\]]*\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)""");
            }
            MatchInfo m;
            re_any.match (text, 0, out m);
            while (m.matches ()) {
                var link = m.fetch (1);
                if (!(link in found)) {found += link;}
                m.next ();
            }
        } catch (RegexError e) {
            warning ("%s", e.message);
        }
        return found;
    }

    /**
     * The link as a path relative to the notes folder, or null for a web address or a
     * path that leaves the folder
     */
    public string? relative_path (string link) {
        if (link.contains ("://") || link.has_prefix ("data:")) {return null;}
        var path = Uri.unescape_string (link) ?? link;
        path = path.replace ("\\", "/");
        if (path.has_prefix ("/") || path == "") {return null;}
        foreach (var part in path.split ("/")) {
            if (part == "..") {return null;}
        }
        while (path.has_prefix ("./")) {path = path.substring (2);}
        return path;
    }

    /**
     * Where the picture of a link is (or would be) on this computer, or null
     */
    public string? file_of (string link) {
        var path = relative_path (link);
        if (path == null || base_dir == null) {return null;}
        return Path.build_filename (base_dir, path);
    }

    public bool is_local (string link) {
        var path = relative_path (link);
        return path != null && path.has_prefix (LOCAL_DIR + "/");
    }

    /** A path made into a link: percent-encoded, slashes kept */
    public string to_link (string path) {
        return Uri.escape_string (path, "/", true);
    }

    /**
     * The picture of a link, or null if it is not here (yet) or cannot be read
     */
    public Gdk.Texture? texture (string link) {
        var file = file_of (link);
        if (file == null) {return null;}
        if (cache == null) {cache = new Gee.HashMap<string, Gdk.Texture> ();}
        if (cache.has_key (file)) {return cache[file];}
        if (!FileUtils.test (file, FileTest.IS_REGULAR)) {return null;}
        try {
            var t = Gdk.Texture.from_filename (file);
            cache[file] = t;
            return t;
        } catch (Error e) {
            debug ("Cannot show %s: %s", file, e.message);
            return null;
        }
    }

    /**
     * A new file name in .local-images: the wanted one, or with " (1)", " (2)" ... added
     */
    private string new_local_path (string wanted) {
        var dir = Path.build_filename (base_dir, LOCAL_DIR);
        DirUtils.create_with_parents (dir, 0700);
        var name = wanted.replace ("/", "-").replace ("\\", "-").strip ();
        if (name == "" || name.has_prefix (".")) {name = "image" + name;}
        var dot = name.last_index_of (".");
        var stem = dot > 0 ? name.substring (0, dot) : name;
        var ext = dot > 0 ? name.substring (dot) : "";
        var candidate = name;
        for (int n = 1; FileUtils.test (Path.build_filename (dir, candidate), FileTest.EXISTS); n++) {
            candidate = "%s (%d)%s".printf (stem, n, ext);
        }
        return LOCAL_DIR + "/" + candidate;
    }

    /**
     * Saves a pasted picture as PNG; returns its link
     */
    public string save_texture (Gdk.Texture texture) throws Error {
        var name = new DateTime.now_local ().format ("image-%Y%m%d-%H%M%S.png");
        var path = new_local_path (name);
        var bytes = texture.save_to_png_bytes ();
        FileUtils.set_data (Path.build_filename (base_dir, path), bytes.get_data ());
        events ().changed ();
        return to_link (path);
    }

    /**
     * Copies a picture file; returns its link
     */
    public string save_file (File source) throws Error {
        var path = new_local_path (source.get_basename () ?? "image");
        var target = File.new_for_path (Path.build_filename (base_dir, path));
        source.copy (target, FileCopyFlags.NONE);
        events ().changed ();
        return to_link (path);
    }

    /**
     * Stores a downloaded picture at the path of its link
     */
    public void store (string link, Bytes data) throws Error {
        var file = file_of (link);
        if (file == null) {return;}
        DirUtils.create_with_parents (Path.get_dirname (file), 0700);
        FileUtils.set_data (file, data.get_data ());
        if (cache != null) {cache.unset (file);}
        events ().changed ();
    }

    /**
     * Whether a file is a picture Fästis can show
     */
    public bool is_image (File file) {
        try {
            var info = file.query_info (FileAttribute.STANDARD_CONTENT_TYPE, FileQueryInfoFlags.NONE);
            var type = info.get_content_type ();
            return type != null && ContentType.is_mime_type (type, "image/*");
        } catch (Error e) {
            return false;
        }
    }
}
