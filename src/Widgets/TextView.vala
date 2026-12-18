/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 *                          2026 sandbranch
 */

/**
 * The text of a sticky note. Inherits HyperTextView to detect links and e-mails.
 *
 * sandbranch: Markdown, in three layers (docs/formatting-review.md):
 *  - styling: bold looks bold, headings are larger, Markdown characters are dimmed,
 *    checkboxes are drawn as boxes you can click; the text itself is never changed
 *  - shortcuts and the formatting bar's actions (Ctrl+B, I, K, E, 1-3, Shift+X, Shift+7,
 *    Shift+8, Shift+9, Shift+D)
 *  - format as you type (can be turned off): "* " and "[] " at the start of a line, lists
 *    continued on Enter and ended on an empty item, Backspace and Tab on list items
 * The rules themselves are in Utils/Markdown.vala.
 */
public class Jorts.TextView : Jorts.HyperTextView {

    public Jorts.TextBuffer list_buffer;

    private Gtk.EventControllerKey keyboard;
    private Spelling.TextBufferAdapter spelling;   // sandbranch

    public string text {
        owned get {return buffer.text.dup ();}
        set {buffer.text = value;}
    }

    public SimpleActionGroup actions {get; construct;}
    public const string ACTION_PREFIX = "textview.";
    public const string ACTION_TOGGLE_LIST = "action_toggle_list";
    public const string ACTION_NUMBERS = "md_numbers";
    public const string ACTION_TASK = "md_task";
    public const string ACTION_BOLD = "md_bold";
    public const string ACTION_ITALIC = "md_italic";
    public const string ACTION_STRIKE = "md_strike";
    public const string ACTION_CODE = "md_code";
    public const string ACTION_LINK = "md_link";
    public const string ACTION_HEADING = "md_heading";   // cycles large, medium, small, normal
    public const string ACTION_H1 = "md_h1";
    public const string ACTION_H2 = "md_h2";
    public const string ACTION_H3 = "md_h3";
    public const string ACTION_DATE = "md_date";
    public const string ACTION_CLEAR_DONE = "md_clear_done";
    public const string ACTION_MOVE_UP = "md_move_up";
    public const string ACTION_MOVE_DOWN = "md_move_down";
    public const string ACTION_IMAGE = "md_image";
    public const string ACTION_INSERT = "insert_text";
    public const string ACTION_SUPERSCRIPT = "md_superscript";
    public const string ACTION_SUBSCRIPT = "md_subscript";   // sandbranch: text at the cursor

    private const GLib.ActionEntry[] ACTION_ENTRIES = {
        { ACTION_TOGGLE_LIST, toggle_list},
        { ACTION_NUMBERS, toggle_numbers},
        { ACTION_TASK, toggle_task},
        { ACTION_BOLD, action_bold},
        { ACTION_ITALIC, action_italic},
        { ACTION_STRIKE, action_strike},
        { ACTION_CODE, action_code},
        { ACTION_LINK, action_link},
        { ACTION_HEADING, action_heading},
        { ACTION_H1, action_h1},
        { ACTION_H2, action_h2},
        { ACTION_H3, action_h3},
        { ACTION_DATE, action_date},
        { ACTION_CLEAR_DONE, action_clear_done},
        { ACTION_MOVE_UP, action_move_up},
        { ACTION_MOVE_DOWN, action_move_down},
        { ACTION_IMAGE, action_image},
        { ACTION_INSERT, action_insert, "s"},
        { ACTION_SUPERSCRIPT, action_superscript},
        { ACTION_SUBSCRIPT, action_subscript},
    };

    /**
     * Shortcuts, also shown in the tooltips of the formatting bar.
     * Not "const": Vala does not NULL-terminate const arrays, and GTK reads a list of
     * accels until NULL, so one action would take the next ones' keys too.
     */
    public static string[] ACCELS_BOLD = {"<Control>b"};
    public static string[] ACCELS_ITALIC = {"<Control>i"};
    public static string[] ACCELS_STRIKE = {"<Control><Shift>x"};
    public static string[] ACCELS_CODE = {"<Control>e"};
    public static string[] ACCELS_LINK = {"<Control>k"};
    public static string[] ACCELS_LIST = {"<Control><Shift>8", "<Shift>F12"};
    public static string[] ACCELS_NUMBERS = {"<Control><Shift>7"};
    public static string[] ACCELS_TASK = {"<Control><Shift>9"};
    public static string[] ACCELS_DATE = {"<Control><Shift>d"};
    public static string[] ACCELS_SUPERSCRIPT = {"<Control><Shift>p"};   // as in LibreOffice
    public static string[] ACCELS_SUBSCRIPT = {"<Control><Shift>b"};

    // Styling
    private Gtk.TextTag tag_mark;
    private Gtk.TextTag tag_bold;
    private Gtk.TextTag tag_italic;
    private Gtk.TextTag tag_strike;
    private Gtk.TextTag tag_code;
    private Gtk.TextTag tag_code_block;
    private Gtk.TextTag tag_h1;
    private Gtk.TextTag tag_h2;
    private Gtk.TextTag tag_h3;
    private Gtk.TextTag tag_quote;
    private Gtk.TextTag tag_rule;
    private Gtk.TextTag tag_done;
    private Gtk.TextTag tag_box;
    private Gtk.TextTag tag_box_pad;   // widens the " " of "[ ]" to the width of "x"
    private Gtk.TextTag tag_link;
    private Gee.HashMap<int, Gtk.TextTag> hang_tags;
    private Gtk.TextTag[] md_tags;

    private uint restyle_id = 0;
    private Gdk.RGBA text_color;
    private bool colors_known = false;
    private bool space_typed = false;

    private struct Box {
        int start;    // offset of "["
        bool done;
    }
    private Box[] boxes = {};

    // sandbranch: pictures, drawn above the line that holds only their link
    private struct Picture {
        int line;
        int width;
        int height;
        Gdk.Texture texture;
        float x;      // where it was last drawn, in buffer coordinates
        float y;
        bool alone;   // its link is hidden: the picture fills the line's own height too
        int shift;    // moved right by this much: centred or right-aligned
    }
    private Gtk.Popover? picture_bar = null;   // align, original size, remove
    private int bar_line = -1;
    private Gtk.ToggleButton[] align_buttons = {};
    // Resizing by the corners
    private int hover_picture = -1;
    private int drag_picture = -1;
    private int drag_start_width;
    private bool drag_from_left;
    const int HANDLE = 9;
    private Picture[] pictures = {};
    private Gtk.TextTag tag_image_link;              // the link, as a small dim caption
    private Gtk.TextTag tag_image_hidden;            // the link, out of sight
    private int cursor_line = -1;
    private Gtk.TextTag[] picture_tags = {};         // room above each picture's line
    private int last_width = 0;
    private int last_height = 0;
    private ulong pictures_changed_id = 0;
    const int PICTURE_MAX_HEIGHT = 320;
    const int PICTURE_GAP = 4;

    public TextView () {
        Object (
            wrap_mode: Gtk.WrapMode.WORD_CHAR,
            bottom_margin: SPACING_DOUBLE,
            left_margin: SPACING_DOUBLE,
            right_margin: SPACING_DOUBLE,
            top_margin: SPACING_STANDARD,
            hexpand: true,
            vexpand: true
        );
    }

    construct {
        actions = new SimpleActionGroup ();
        actions.add_action_entries (ACTION_ENTRIES, this);
        insert_action_group ("textview", actions);

        unowned var app = ((Gtk.Application) GLib.Application.get_default ());
        app.set_accels_for_action (ACTION_PREFIX + ACTION_TOGGLE_LIST, ACCELS_LIST);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_NUMBERS, ACCELS_NUMBERS);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_TASK, ACCELS_TASK);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_BOLD, ACCELS_BOLD);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_ITALIC, ACCELS_ITALIC);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_STRIKE, ACCELS_STRIKE);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_CODE, ACCELS_CODE);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_LINK, ACCELS_LINK);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_H1, {"<Control>1"});
        app.set_accels_for_action (ACTION_PREFIX + ACTION_H2, {"<Control>2"});
        app.set_accels_for_action (ACTION_PREFIX + ACTION_H3, {"<Control>3"});
        app.set_accels_for_action (ACTION_PREFIX + ACTION_DATE, ACCELS_DATE);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_SUPERSCRIPT, ACCELS_SUPERSCRIPT);
        app.set_accels_for_action (ACTION_PREFIX + ACTION_SUBSCRIPT, ACCELS_SUBSCRIPT);

        // Capture phase: before GtkSourceView's own key handling, which would take Tab and
        // the space that ends "* " for itself
        keyboard = new Gtk.EventControllerKey () {
            propagation_phase = Gtk.PropagationPhase.CAPTURE
        };
        keyboard.key_pressed.connect (on_key_pressed);
        add_controller (keyboard);

        // Clicking a checkbox ticks it. In the capture phase, before the text view moves
        // the cursor.
        var click = new Gtk.GestureClick () {
            button = Gdk.BUTTON_PRIMARY,
            propagation_phase = Gtk.PropagationPhase.CAPTURE
        };
        click.pressed.connect (on_pressed);
        add_controller (click);

        // Alternate way to access preferences
        var menuitem_pref = new GLib.MenuItem (
            _("Show Preferences"),
            Application.ACTION_PREFIX + Application.ACTION_SHOW_PREFERENCES
        );
        var menuitem_quit = new GLib.MenuItem (
            _("Quit %s").printf (NICENAME),
            Application.ACTION_PREFIX + Application.ACTION_QUIT
        );
        var extra = new GLib.Menu ();
        var section = new GLib.Menu ();
        section.append_item (menuitem_pref);
        section.append_item (menuitem_quit);

        list_buffer = new Jorts.TextBuffer ();
        buffer = (Gtk.TextBuffer)list_buffer;

        // sandbranch: spell checking (off unless turned on in Preferences). Suggestions and
        // the language are in the right-click menu.
        spelling = new Spelling.TextBufferAdapter (list_buffer, Spelling.Checker.get_default ());
        insert_action_group ("spelling", spelling);
        Application.settings.bind (KEY_SPELLCHECK, spelling, "enabled", SettingsBindFlags.GET);
        extra.append_section (null, spelling.get_menu_model ());
        extra.append_section (null, section);
        extra_menu = extra;

        create_tags ();
        buffer.changed.connect (queue_restyle);
        buffer.insert_text.connect_after (on_text_inserted);

        realize.connect (() => {
            queue_restyle ();
            var window = get_root () as Gtk.Window;
            if (window != null) {
                window.notify["is-active"].connect (update_code_font);
            }
        });
        Application.settings.changed[KEY_SCRIBBLY].connect (update_code_font);
        notify["monospace"].connect (queue_refresh_indentation);

        // sandbranch: pictures: pasted, dropped, or downloaded by the sync
        paste_clipboard.connect (on_paste);
        var drop = new Gtk.DropTarget (typeof (Gdk.FileList), Gdk.DragAction.COPY);
        drop.drop.connect (on_drop);
        add_controller (drop);
        pictures_changed_id = Attachments.events ().changed.connect (queue_restyle);
        var motion = new Gtk.EventControllerMotion ();
        motion.motion.connect (on_motion);
        motion.leave.connect (() => {
            if (hover_picture >= 0) {hover_picture = -1; queue_draw ();}
            set_cursor_from_name (null);
        });
        add_controller (motion);
        // Dragging a picture's corner resizes it; anywhere else the drag selects text
        var resize = new Gtk.GestureDrag () {
            button = Gdk.BUTTON_PRIMARY,
            propagation_phase = Gtk.PropagationPhase.CAPTURE
        };
        resize.drag_begin.connect (on_drag_begin);
        resize.drag_update.connect (on_drag_update);
        resize.drag_end.connect (on_drag_end);
        add_controller (resize);
        // A click on a picture (not a corner) opens its bar
        var picture_click = new Gtk.GestureClick () {
            button = Gdk.BUTTON_PRIMARY,
            propagation_phase = Gtk.PropagationPhase.CAPTURE
        };
        picture_click.released.connect (on_picture_click);
        add_controller (picture_click);
        buffer.notify["cursor-position"].connect (() => {
            if (pictures.length == 0) {return;}
            Gtk.TextIter it;
            buffer.get_iter_at_mark (out it, buffer.get_insert ());
            var line = it.get_line ();
            if (line == cursor_line) {return;}
            foreach (var p in pictures) {
                if (p.line == line || p.line == cursor_line) {queue_restyle (); break;}
            }
            cursor_line = line;
        });
    }

    public override void dispose () {
        if (picture_bar != null) {
            picture_bar.unparent ();
            picture_bar = null;
        }
        if (pictures_changed_id != 0) {
            Attachments.events ().disconnect (pictures_changed_id);
            pictures_changed_id = 0;
        }
        base.dispose ();
    }

    /* ------------------------------------------------------------------ */
    /* Styling                                                             */
    /* ------------------------------------------------------------------ */

    private void create_tags () {
        tag_mark = buffer.create_tag ("md-mark");
        tag_bold = buffer.create_tag ("md-bold", "weight", Pango.Weight.BOLD);
        tag_italic = buffer.create_tag ("md-italic", "style", Pango.Style.ITALIC);
        tag_strike = buffer.create_tag ("md-strike", "strikethrough", true);
        tag_code = buffer.create_tag ("md-code", "family", "monospace");
        tag_code_block = buffer.create_tag ("md-code-block", "family", "monospace");
        tag_h1 = buffer.create_tag ("md-h1", "weight", Pango.Weight.BOLD, "scale", 1.5);
        tag_h2 = buffer.create_tag ("md-h2", "weight", Pango.Weight.BOLD, "scale", 1.25);
        tag_h3 = buffer.create_tag ("md-h3", "weight", Pango.Weight.BOLD, "scale", 1.1);
        tag_quote = buffer.create_tag ("md-quote", "style", Pango.Style.ITALIC);
        tag_rule = buffer.create_tag ("md-rule");
        tag_done = buffer.create_tag ("md-done", "strikethrough", true);
        tag_box = buffer.create_tag ("md-box");
        tag_box_pad = buffer.create_tag ("md-box-pad");
        tag_link = buffer.create_tag ("md-link", "underline", Pango.Underline.SINGLE);
        tag_image_link = buffer.create_tag ("md-image-link", "scale", 0.75);
        // Not quite transparent: a fully transparent colour is ignored
        tag_image_hidden = buffer.create_tag ("md-image-hidden", "size-points", 0.5, "pixels-below-lines", 0, "pixels-inside-wrap", 0,
                                              "foreground-rgba", Gdk.RGBA () {red = 0, green = 0, blue = 0, alpha = 0.002f});
        hang_tags = new Gee.HashMap<int, Gtk.TextTag> ();
        md_tags = {tag_mark, tag_bold, tag_italic, tag_strike, tag_code, tag_code_block, tag_h1,
                   tag_h2, tag_h3, tag_quote, tag_rule, tag_done, tag_box, tag_box_pad, tag_link};
    }

    /**
     * Dimmed colours follow the note's text colour, which depends on the note colour and
     * on dark mode. Checked on every frame, updated when it changed.
     */
    public override void snapshot (Gtk.Snapshot snapshot) {
        var color = get_color ();
        if (!colors_known || !color.equal (text_color)) {
            text_color = color;
            colors_known = true;
            Idle.add (() => {update_colors (); return Source.REMOVE;});
        }
        base.snapshot (snapshot);
    }

    private Gdk.RGBA with_alpha (double alpha) {
        var c = text_color;
        c.alpha = (float) (c.alpha * alpha);
        return c;
    }

    private void update_colors () {
        tag_mark.foreground_rgba = with_alpha (0.4);
        tag_rule.foreground_rgba = with_alpha (0.35);
        tag_done.foreground_rgba = with_alpha (0.5);
        tag_image_link.foreground_rgba = with_alpha (0.4);
        tag_quote.foreground_rgba = with_alpha (0.8);
        tag_code.background_rgba = with_alpha (0.08);
        tag_code_block.paragraph_background_rgba = with_alpha (0.06);
        // Drawn instead, see snapshot_layer. Not quite 0: a fully transparent colour is ignored.
        tag_box.foreground_rgba = with_alpha (0.002);
        queue_draw ();
    }

    /**
     * Scribble mode swaps the note's font when the note is not focused; code must not
     * keep a readable font then.
     */
    private void update_code_font () {
        var window = get_root () as Gtk.Window;
        var scribbled = window != null && window.has_css_class (STYLE_SCRIBBLED) && !window.is_active;
        tag_code.family_set = !scribbled;
        tag_code_block.family_set = !scribbled;
    }

    private void queue_restyle () {
        if (restyle_id != 0) {return;}
        restyle_id = Idle.add (() => {
            restyle_id = 0;
            restyle ();
            return Source.REMOVE;
        });
    }

    public void queue_refresh_indentation () {
        // Hanging indents are measured in pixels: redo them for the new font size
        foreach (var tag in hang_tags.values) {buffer.tag_table.remove (tag);}
        hang_tags.clear ();
        queue_restyle ();
    }

    private void restyle () {
        Gtk.TextIter start, end;
        buffer.get_bounds (out start, out end);
        foreach (var tag in md_tags) {buffer.remove_tag (tag, start, end);}
        foreach (var tag in hang_tags.values) {buffer.remove_tag (tag, start, end);}

        // Ticked and unticked boxes take the same room, so their text lines up
        tag_box_pad.letter_spacing = (text_width ("x") - text_width (" ")) * Pango.SCALE;

        Box[] found = {};
        var text = buffer.text;
        foreach (var span in Md.scan (text)) {
            Gtk.TextTag? tag = null;
            switch (span.style) {
                case Md.Style.MARK: tag = tag_mark; break;
                case Md.Style.BOLD: tag = tag_bold; break;
                case Md.Style.ITALIC: tag = tag_italic; break;
                case Md.Style.STRIKE: tag = tag_strike; break;
                case Md.Style.CODE: tag = tag_code; break;
                case Md.Style.CODE_BLOCK: tag = tag_code_block; break;
                case Md.Style.H1: tag = tag_h1; break;
                case Md.Style.H2: tag = tag_h2; break;
                case Md.Style.H3: tag = tag_h3; break;
                case Md.Style.QUOTE: tag = tag_quote; break;
                case Md.Style.RULE: tag = tag_rule; break;
                case Md.Style.DONE: tag = tag_done; break;
                case Md.Style.LINK: tag = tag_link; break;
                case Md.Style.BOX:
                    tag = tag_box;
                    found += Box () {start = span.start, done = span.n == 1};
                    if (span.n == 0) {
                        Gtk.TextIter p1, p2;
                        buffer.get_iter_at_offset (out p1, span.start + 1);
                        buffer.get_iter_at_offset (out p2, span.start + 2);
                        buffer.apply_tag (tag_box_pad, p1, p2);
                    }
                    break;
                case Md.Style.HANG:
                    Gtk.TextIter ls;
                    buffer.get_iter_at_offset (out ls, span.start);
                    var prefix = list_buffer.line_text (ls.get_line ());
                    tag = hang_tag (Md.sub (prefix, 0, span.n));
                    break;
            }
            Gtk.TextIter a, b;
            buffer.get_iter_at_offset (out a, span.start);
            buffer.get_iter_at_offset (out b, span.end);
            if (span.style == Md.Style.HANG || span.style == Md.Style.CODE_BLOCK) {
                // Paragraph properties apply from the line's first character
                if (!b.ends_line ()) {b.forward_to_line_end ();}
            }
            buffer.apply_tag (tag, a, b);
        }
        boxes = found;
        restyle_pictures ();
        queue_draw ();
    }

    /**
     * sandbranch: a line holding only ![](link) gets room above it for the picture, as
     * wide as the note allows and at most PICTURE_MAX_HEIGHT high. The link stays, small
     * and dim, as its caption: deleting the line removes the picture.
     */
    private void restyle_pictures () {
        foreach (var tag in picture_tags) {buffer.tag_table.remove (tag);}
        picture_tags = {};
        Gtk.TextIter start, end;
        buffer.get_bounds (out start, out end);
        buffer.remove_tag (tag_image_link, start, end);
        buffer.remove_tag (tag_image_hidden, start, end);
        Gtk.TextIter cursor;
        buffer.get_iter_at_mark (out cursor, buffer.get_insert ());
        cursor_line = cursor.get_line ();

        Picture[] found = {};
        // Always smaller than the note: as wide as its text, as high as what shows
        var avail = get_width () - left_margin - right_margin - 2;
        if (avail < 48) {avail = 240;}
        var max_height = get_height () - top_margin - bottom_margin - 40;
        if (max_height < 48) {max_height = PICTURE_MAX_HEIGHT;}
        var lines = list_buffer.lines ();
        for (var i = 0; i < lines.length; i++) {
            if (!lines[i].contains ("![")) {continue;}
            var link = Attachments.image_on_line (lines[i]);
            if (link == null) {continue;}
            Gtk.TextIter a, b;
            buffer.get_iter_at_line (out a, i);
            b = a;
            if (!b.ends_line ()) {b.forward_to_line_end ();}
            var texture = Attachments.texture (link);
            // A picture that is here shows alone; its link appears, as a small caption,
            // only while the cursor is on its line (click the picture to get there)
            if (texture != null && i != cursor_line) {
                // The line break too, or it keeps a full line's height
                var nl = b;
                nl.forward_char ();
                buffer.apply_tag (tag_image_hidden, a, nl);
            } else {
                buffer.apply_tag (tag_image_link, a, b);
            }
            if (texture == null) {continue;}
            var wanted = Attachments.width_on_line (lines[i]);
            int w = int.min (wanted > 0 ? wanted : texture.width, avail);
            int h = (int) ((double) w * texture.height / int.max (1, texture.width));
            // Unsized pictures stay modest; a size set by dragging is kept, within the note
            int cap = wanted > 0 ? max_height : int.min (max_height, PICTURE_MAX_HEIGHT);
            if (h > cap) {
                h = cap;
                w = (int) ((double) h * texture.width / int.max (1, texture.height));
            }
            if (drag_picture >= 0 && drag_picture < pictures.length && pictures[drag_picture].line == i) {
                // Being resized: keep the size the drag gives
                w = pictures[drag_picture].width;
                h = pictures[drag_picture].height;
            }
            // GTK keeps a full line's height even for the hidden link: the picture uses it
            var alone = i != cursor_line;
            var room = h + 2 * PICTURE_GAP - (alone ? text_height () : 0);
            var tag = buffer.create_tag (null, "pixels-above-lines", int.max (0, room));
            buffer.apply_tag (tag, a, b);
            picture_tags += tag;
            var align = Attachments.align_on_line (lines[i]);
            var shift = align == Attachments.Align.LEFT ? 0
                        : align == Attachments.Align.CENTER ? (avail - w) / 2 : avail - w;
            found += Picture () {line = i, width = w, height = h, texture = texture, alone = alone,
                                 shift = int.max (0, shift)};
        }
        pictures = found;
    }

    public override void size_allocate (int width, int height, int baseline) {
        base.size_allocate (width, height, baseline);
        if (picture_bar != null) {picture_bar.present ();}
        // Pictures fit the note's width: a narrower note makes them smaller
        if (width != last_width || height != last_height) {
            last_width = width;
            last_height = height;
            if (pictures.length > 0 || buffer.text.contains ("![")) {queue_restyle ();}
        }
    }

    private int text_height () {
        int width, height;
        create_pango_layout ("Xy").get_pixel_size (out width, out height);
        return height;
    }

    private int text_width (string s) {
        int width, height;
        create_pango_layout (s).get_pixel_size (out width, out height);
        return width;
    }

    /**
     * Wrapped lines of a list item line up under its text, not under the marker
     */
    private Gtk.TextTag hang_tag (string prefix) {
        var layout = create_pango_layout (prefix);
        int width, height;
        layout.get_pixel_size (out width, out height);
        var tag = hang_tags[width];
        if (tag == null) {
            // GTK keeps the first line at the margin and moves the wrapped lines in
            tag = buffer.create_tag (null,
                "accumulative-margin", true,
                "left-margin", 0,
                "indent", -width);
            hang_tags[width] = tag;
        }
        return tag;
    }

    /**
     * Checkboxes: the "[ ]" text is invisible, a box is drawn over it
     */
    public override void snapshot_layer (Gtk.TextViewLayer layer, Gtk.Snapshot snapshot) {
        base.snapshot_layer (layer, snapshot);
        if (layer == Gtk.TextViewLayer.BELOW_TEXT) {
            draw_pictures (snapshot);
            return;
        }
        if (layer != Gtk.TextViewLayer.ABOVE_TEXT || boxes.length == 0) {return;}
        var color = with_alpha (0.75);
        var fill = with_alpha (0.85);
        Gdk.RGBA tick = {1, 1, 1, 0.95f};

        foreach (var box in boxes) {
            if (box.start + 3 > buffer.get_char_count ()) {continue;}
            Gtk.TextIter a, b;
            buffer.get_iter_at_offset (out a, box.start);
            buffer.get_iter_at_offset (out b, box.start + 2);
            Gdk.Rectangle ra, rb;
            get_iter_location (a, out ra);
            get_iter_location (b, out rb);
            if (ra.y != rb.y) {continue;}   // wrapped in the middle: leave it

            float size = ra.height * 0.62f;
            float cx = (ra.x + rb.x + rb.width) / 2.0f;
            float cy = ra.y + ra.height / 2.0f;
            Graphene.Rect rect = {};
            rect.init (cx - size / 2, cy - size / 2, size, size);
            Gsk.RoundedRect rounded = {};
            rounded.init_from_rect (rect, size * 0.22f);

            if (box.done) {
                snapshot.push_rounded_clip (rounded);
                snapshot.append_color (fill, rect);
                snapshot.pop ();
                var path = new Gsk.PathBuilder ();
                path.move_to (cx - size * 0.27f, cy + size * 0.02f);
                path.line_to (cx - size * 0.07f, cy + size * 0.21f);
                path.line_to (cx + size * 0.28f, cy - size * 0.2f);
                var stroke = new Gsk.Stroke (size * 0.14f);
                stroke.set_line_cap (Gsk.LineCap.ROUND);
                stroke.set_line_join (Gsk.LineJoin.ROUND);
                snapshot.append_stroke (path.to_path (), stroke, tick);
            } else {
                float w = float.max (1.2f, size * 0.1f);
                snapshot.append_border (rounded, {w, w, w, w}, {color, color, color, color});
            }
        }
    }

    private void draw_pictures (Gtk.Snapshot snapshot) {
        for (var n = 0; n < pictures.length; n++) {
            var picture = pictures[n];
            if (picture.line >= buffer.get_line_count ()) {continue;}
            Gtk.TextIter it;
            buffer.get_iter_at_line (out it, picture.line);
            int y, height;
            get_line_yrange (it, out y, out height);
            Gdk.Rectangle at;
            get_iter_location (it, out at);
            Graphene.Rect rect = {};
            var top = picture.alone ? y + height - picture.height - PICTURE_GAP : y + PICTURE_GAP;
            rect.init (at.x + picture.shift, top, picture.width, picture.height);
            Gsk.RoundedRect rounded = {};
            rounded.init_from_rect (rect, 6);
            snapshot.push_rounded_clip (rounded);
            snapshot.append_texture (picture.texture, rect);
            snapshot.pop ();
            pictures[n].x = at.x + picture.shift;     // into the array: a struct taken out is a copy
            pictures[n].y = top;

            // Four corner handles while the pointer is on it, it is being resized, or the
            // cursor is on its line
            if (editable && (n == hover_picture || n == drag_picture || picture.line == cursor_line)) {
                var ring = with_alpha (0.85);
                Gdk.RGBA fill = {1, 1, 1, 0.95f};
                float[] xs = {rect.get_x (), rect.get_x () + rect.get_width ()};
                float[] ys = {rect.get_y (), rect.get_y () + rect.get_height ()};
                var outline = Gsk.RoundedRect ();
                outline.init_from_rect (rect, 6);
                snapshot.append_border (outline, {1, 1, 1, 1}, {ring, ring, ring, ring});
                foreach (var hx in xs) {
                    foreach (var hy in ys) {
                        Graphene.Rect h = {};
                        h.init (hx - HANDLE / 2f, hy - HANDLE / 2f, HANDLE, HANDLE);
                        var r = Gsk.RoundedRect ();
                        r.init_from_rect (h, HANDLE / 2f);
                        snapshot.push_rounded_clip (r);
                        snapshot.append_color (fill, h);
                        snapshot.pop ();
                        snapshot.append_border (r, {1.5f, 1.5f, 1.5f, 1.5f}, {ring, ring, ring, ring});
                    }
                }
            }
        }
    }

    /**
     * The picture under a point (widget coordinates), and which corner if any:
     * 0 none, 1 top left, 2 top right, 3 bottom left, 4 bottom right
     */
    private int picture_at (double wx, double wy, out int corner) {
        corner = 0;
        int bx, by;
        window_to_buffer_coords (Gtk.TextWindowType.WIDGET, (int) wx, (int) wy, out bx, out by);
        for (var n = 0; n < pictures.length; n++) {
            var p = pictures[n];
            float l = p.x, t = p.y, r = p.x + p.width, b = p.y + p.height;
            var near = HANDLE;
            bool at_l = (bx - l).abs () <= near, at_r = (bx - r).abs () <= near;
            bool at_t = (by - t).abs () <= near, at_b = (by - b).abs () <= near;
            if ((at_l || at_r) && (at_t || at_b)) {
                corner = (at_t ? 0 : 2) + (at_l ? 1 : 2);
                return n;
            }
            if (bx >= l && bx <= r && by >= t && by <= b) {return n;}
        }
        return -1;
    }

    private void on_motion (double x, double y) {
        if (drag_picture >= 0) {return;}
        int corner = 0;
        var n = editable ? picture_at (x, y, out corner) : -1;
        if (n < 0) {corner = 0;}
        if (n != hover_picture) {
            hover_picture = n;
            queue_draw ();
        }
        set_cursor_from_name (corner == 1 || corner == 4 ? "nwse-resize"
                              : corner == 2 || corner == 3 ? "nesw-resize" : null);
    }

    /* ---- the picture bar: align, original size, remove ---- */

    private void on_picture_click (Gtk.GestureClick gesture, int n_press, double x, double y) {
        if (!editable || n_press != 1) {return;}
        int corner = 0;
        var n = picture_at (x, y, out corner);
        if (n < 0 || corner != 0) {return;}
        show_picture_bar (n);
    }

    private void show_picture_bar (int n) {
        if (picture_bar == null) {build_picture_bar ();}
        var p = pictures[n];
        bar_line = p.line;
        var align = Attachments.align_on_line (list_buffer.line_text (p.line));
        for (var i = 0; i < align_buttons.length; i++) {
            align_buttons[i].active = i == (int) align;
        }
        int wx, wy;
        buffer_to_window_coords (Gtk.TextWindowType.WIDGET, (int) p.x, (int) p.y, out wx, out wy);
        picture_bar.pointing_to = Gdk.Rectangle () {x = wx, y = wy, width = p.width, height = 1};
        picture_bar.popup ();
    }

    private void build_picture_bar () {
        var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
        var aligns = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
        aligns.add_css_class ("linked");
        string[] icons = {"format-justify-left-symbolic", "format-justify-center-symbolic", "format-justify-right-symbolic"};
        string[] tips = {_("Left"), _("Centre"), _("Right")};
        Gtk.ToggleButton? first = null;
        for (var i = 0; i < 3; i++) {
            var b = new Gtk.ToggleButton () {icon_name = icons[i], tooltip_text = tips[i]};
            if (first == null) {first = b;} else {b.group = first;}
            var align = (Attachments.Align) i;
            b.toggled.connect (() => {if (b.active) {set_picture_options (-1, align);}});
            aligns.append (b);
            align_buttons += b;
        }
        row.append (aligns);
        var original = new Gtk.Button.from_icon_name ("zoom-original-symbolic") {
            tooltip_text = _("Original size")
        };
        original.clicked.connect (() => {set_picture_options (0, null);});
        row.append (original);
        var remove = new Gtk.Button.from_icon_name ("user-trash-symbolic") {
            tooltip_text = _("Remove the picture (Ctrl+Z brings it back)")
        };
        remove.add_css_class ("destructive-action");
        remove.clicked.connect (remove_picture);
        row.append (remove);

        picture_bar = new Gtk.Popover () {
            child = row,
            position = Gtk.PositionType.TOP,
            has_arrow = true
        };
        picture_bar.set_parent (this);
    }

    /** width -1: keep it; align null: keep it */
    private void set_picture_options (int width, Attachments.Align? align) {
        if (bar_line < 0 || bar_line >= buffer.get_line_count ()) {return;}
        var line = list_buffer.line_text (bar_line);
        if (Attachments.image_on_line (line) == null) {return;}
        var w = width >= 0 ? width : Attachments.width_on_line (line);
        var a = align ?? Attachments.align_on_line (line);
        var changed = Attachments.with_options (line, w, a);
        if (changed == line) {return;}
        buffer.begin_user_action ();
        list_buffer.replace_line (bar_line, changed);
        buffer.end_user_action ();
        queue_restyle ();
        if (width == 0) {picture_bar.popdown ();}
    }

    /** The picture's whole line goes, as one undo step */
    private void remove_picture () {
        picture_bar.popdown ();
        if (bar_line < 0 || bar_line >= buffer.get_line_count ()) {return;}
        Gtk.TextIter a, b;
        buffer.get_iter_at_line (out a, bar_line);
        b = a;
        if (!b.forward_line ()) {
            // The last line: take the line break before it instead
            b.forward_to_line_end ();
            if (bar_line > 0) {a.backward_char ();}
        }
        buffer.begin_user_action ();
        buffer.delete (ref a, ref b);
        buffer.end_user_action ();
        bar_line = -1;
        grab_focus ();
    }

    private void on_drag_begin (Gtk.GestureDrag gesture, double x, double y) {
        int corner = 0;
        var n = editable ? picture_at (x, y, out corner) : -1;
        if (n < 0 || corner == 0) {
            gesture.set_state (Gtk.EventSequenceState.DENIED);
            return;
        }
        gesture.set_state (Gtk.EventSequenceState.CLAIMED);
        drag_picture = n;
        drag_start_width = pictures[n].width;
        drag_from_left = corner == 1 || corner == 3;
    }

    private void on_drag_update (Gtk.GestureDrag gesture, double dx, double dy) {
        if (drag_picture < 0 || drag_picture >= pictures.length) {return;}
        var p = pictures[drag_picture];
        var avail = get_width () - left_margin - right_margin - 2;
        var max_height = get_height () - top_margin - bottom_margin - 40;
        int w = drag_start_width + (int) (drag_from_left ? -dx : dx);
        w = w.clamp (32, int.max (32, avail));
        int h = (int) ((double) w * p.texture.height / int.max (1, p.texture.width));
        if (max_height > 48 && h > max_height) {
            h = max_height;
            w = (int) ((double) h * p.texture.width / int.max (1, p.texture.height));
        }
        pictures[drag_picture].width = w;
        pictures[drag_picture].height = h;
        queue_restyle ();
    }

    private void on_drag_end (Gtk.GestureDrag gesture, double dx, double dy) {
        if (drag_picture < 0 || drag_picture >= pictures.length) {
            drag_picture = -1;
            return;
        }
        var p = pictures[drag_picture];
        drag_picture = -1;
        // The width goes into the line itself, so it is saved and synced: ![|300](link)
        var line = list_buffer.line_text (p.line);
        var sized = Attachments.with_width (line, p.width);
        if (sized != line) {
            buffer.begin_user_action ();
            list_buffer.replace_line (p.line, sized);
            buffer.end_user_action ();
        }
        queue_restyle ();
    }

    /* ------------------------------------------------------------------ */
    /* sandbranch: adding pictures                                         */
    /* ------------------------------------------------------------------ */

    /**
     * Puts a picture's link on a line of its own at the cursor, as one undo step
     */
    public void insert_picture (string link) {
        Gtk.TextIter at;
        buffer.get_iter_at_mark (out at, buffer.get_insert ());
        var text = "![](%s)".printf (link);
        if (!at.starts_line ()) {text = "\n" + text;}
        if (!at.ends_line () || at.is_end ()) {text += "\n";}
        buffer.begin_user_action ();
        buffer.delete_selection (true, true);
        buffer.insert_at_cursor (text, -1);
        buffer.end_user_action ();
        scroll_mark_onscreen (buffer.get_insert ());
    }

    /**
     * Ctrl+V with a picture on the clipboard (a screenshot, an image copied in a
     * browser) or picture files copied in the file manager. Text wins when there is
     * text too, as when cells are copied from a spreadsheet.
     */
    private void on_paste () {
        if (!editable) {return;}
        var clipboard = get_clipboard ();
        // From another app the clipboard lists MIME types only: add the types they can
        // become, or copied files (which also come as a picture of their icons) would
        // not be seen as files
        var formats = clipboard.get_formats ().union_deserialize_gtypes ();
        if (formats.contain_mime_type ("text/plain") || formats.contain_mime_type ("text/plain;charset=utf-8")) {
            if (!formats.contain_gtype (typeof (Gdk.FileList))) {return;}
        }
        if (formats.contain_gtype (typeof (Gdk.FileList))) {
            Signal.stop_emission_by_name (this, "paste-clipboard");
            clipboard.read_value_async.begin (typeof (Gdk.FileList), Priority.DEFAULT, null, (obj, res) => {
                try {
                    var value = clipboard.read_value_async.end (res);
                    var list = (Gdk.FileList) value.get_boxed ();
                    if (!add_files (files_of (list))) {
                        // Not pictures: paste the file names as text, as before
                        clipboard.read_text_async.begin (null, (o, r) => {
                            try {
                                var t = clipboard.read_text_async.end (r);
                                if (t != null) {buffer.insert_at_cursor (t, -1);}
                            } catch (Error e) {}
                        });
                    }
                } catch (Error e) {
                    warning ("Cannot paste: %s", e.message);
                }
            });
            return;
        }
        if (formats.contain_gtype (typeof (Gdk.Texture))) {
            Signal.stop_emission_by_name (this, "paste-clipboard");
            clipboard.read_texture_async.begin (null, (obj, res) => {
                try {
                    var texture = clipboard.read_texture_async.end (res);
                    if (texture != null) {insert_picture (Attachments.save_texture (texture));}
                } catch (Error e) {
                    warning ("Cannot paste the picture: %s", e.message);
                }
            });
        }
    }

    /**
     * Changes a picture's link where it stands, without touching the cursor or the rest
     * of the text (the sync does this once a picture is on Nextcloud)
     */
    public void replace_link (string old_link, string new_link) {
        Gtk.TextIter start, a, b;
        buffer.get_start_iter (out start);
        var needle = "](" + old_link;
        while (start.forward_search (needle, Gtk.TextSearchFlags.TEXT_ONLY, out a, out b, null)) {
            a.forward_chars (2);
            buffer.delete (ref a, ref b);
            buffer.insert (ref a, new_link, -1);
            start = a;
        }
    }

    private bool on_drop (Gtk.DropTarget target, Value value, double x, double y) {
        if (!editable) {return false;}
        int bx, by;
        window_to_buffer_coords (Gtk.TextWindowType.WIDGET, (int) x, (int) y, out bx, out by);
        Gtk.TextIter it;
        get_iter_at_location (out it, bx, by);
        buffer.place_cursor (it);
        return add_files (files_of ((Gdk.FileList) value.get_boxed ()));
    }

    /**
     * Copies the pictures among the files into the note; false if there were none
     */
    private static File[] files_of (Gdk.FileList list) {
        File[] files = {};
        foreach (unowned var file in list.get_files ()) {files += file;}
        return files;
    }

    private bool add_files (File[] files) {
        var added = false;
        foreach (var file in files) {
            if (!Attachments.is_image (file)) {continue;}
            try {
                insert_picture (Attachments.save_file (file));
                added = true;
            } catch (Error e) {
                warning ("Cannot add %s: %s", file.get_path () ?? "?", e.message);
            }
        }
        return added;
    }

    private void action_image () {
        var filter = new Gtk.FileFilter () {name = _("Pictures")};
        filter.add_mime_type ("image/*");
        var filters = new ListStore (typeof (Gtk.FileFilter));
        filters.append (filter);
        var dialog = new Gtk.FileDialog () {
            title = _("Add a picture"),
            filters = filters,
            default_filter = filter
        };
        dialog.open_multiple.begin (get_root () as Gtk.Window, null, (obj, res) => {
            try {
                var model = dialog.open_multiple.end (res);
                File[] files = {};
                for (uint i = 0; i < model.get_n_items (); i++) {
                    files += (File) model.get_item (i);
                }
                add_files (files);
                grab_focus ();
            } catch (Error e) {
                // Cancelled
            }
        });
    }

    private void on_pressed (Gtk.GestureClick gesture, int n_press, double x, double y) {
        if (boxes.length == 0 || !editable) {return;}
        int bx, by;
        window_to_buffer_coords (Gtk.TextWindowType.WIDGET, (int) x, (int) y, out bx, out by);
        Gtk.TextIter it;
        if (!get_iter_at_location (out it, bx, by)) {return;}
        var offset = it.get_offset ();
        foreach (var box in boxes) {
            if (offset >= box.start && offset < box.start + 3) {
                buffer.begin_user_action ();
                list_buffer.replace_range (box.start + 1, box.start + 2, box.done ? " " : "x");
                buffer.end_user_action ();
                gesture.set_state (Gtk.EventSequenceState.CLAIMED);
                return;
            }
        }
    }

    /* ------------------------------------------------------------------ */
    /* Format as you type                                                  */
    /* ------------------------------------------------------------------ */

    private bool auto () {
        return Application.settings.get_boolean (KEY_AUTOFORMAT);
    }

    private bool has_selection () {
        Gtk.TextIter a, b;
        return buffer.get_selection_bounds (out a, out b);
    }

    /**
     * Inside a ``` code block nothing is formatted
     */
    private bool in_code_block (int line) {
        var lines = list_buffer.lines ();
        var inside = false;
        for (var i = 0; i < line && i < lines.length; i++) {
            var l = lines[i].chug ();
            if (l.has_prefix ("```") || l.has_prefix ("~~~")) {inside = !inside;}
        }
        return inside;
    }

    private bool on_key_pressed (uint keyval, uint keycode, Gdk.ModifierType state) {
        if (!editable) {return false;}
        var ctrl = (state & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.ALT_MASK)) != 0;
        var shift = (state & Gdk.ModifierType.SHIFT_MASK) != 0;

        // Ctrl+Shift+7, 8, 9: with Shift held the key is "&", "*", "(" (or, on a Swedish
        // keyboard, "/", "(", ")"), so GTK's accels never match. Go by the digit on the key.
        if ((state & Gdk.ModifierType.CONTROL_MASK) != 0 && shift) {
            uint plain;
            int group = (int) keyboard.get_group ();
            if (get_display ().translate_key (keycode, 0, group, out plain, null, null, null)) {
                switch (plain) {
                    case Gdk.Key.@7: toggle_numbers (); return true;
                    case Gdk.Key.@8: toggle_list (); return true;
                    case Gdk.Key.@9: toggle_task (); return true;
                    default: break;
                }
            }
        }
        // Ctrl+Shift+Up/Down moves lines; handled here because the text view itself uses
        // the keys to select by paragraph
        if ((state & Gdk.ModifierType.CONTROL_MASK) != 0 && shift) {
            switch (keyval) {
                case Gdk.Key.Up:
                case Gdk.Key.KP_Up:
                    action_move_up ();
                    return true;
                case Gdk.Key.Down:
                case Gdk.Key.KP_Down:
                    action_move_down ();
                    return true;
                default:
                    break;
            }
        }
        if (ctrl || !auto ()) {return false;}

        switch (keyval) {
            case Gdk.Key.Return:
            case Gdk.Key.KP_Enter:
                return on_enter (shift);
            case Gdk.Key.BackSpace:
                return on_backspace ();
            case Gdk.Key.Tab:
            case Gdk.Key.ISO_Left_Tab:
                return on_tab (shift || keyval == Gdk.Key.ISO_Left_Tab);
            case Gdk.Key.space:
                space_typed = true;
                return false;
            default:
                return false;
        }
    }

    /**
     * "* " becomes "- ", "[] " a checkbox. Done just after the space arrives, as its own
     * undo step, so Ctrl+Z brings back exactly what was typed.
     */
    private void on_text_inserted (ref Gtk.TextIter pos, string new_text, int length) {
        if (!space_typed || new_text != " ") {return;}
        space_typed = false;
        Idle.add (() => {
            int column;
            var line = list_buffer.cursor_line (out column);
            var before = Md.sub (list_buffer.line_text (line), 0, column);
            var replacement = Md.autoformat (before);
            if (replacement != null && !in_code_block (line)) {
                Gtk.TextIter start;
                buffer.get_iter_at_line (out start, line);
                var offset = start.get_offset ();
                buffer.begin_user_action ();
                list_buffer.replace_range (offset, offset + column, replacement);
                buffer.end_user_action ();
            }
            return Source.REMOVE;
        });
    }

    private bool on_enter (bool shift) {
        if (has_selection ()) {return false;}
        int column;
        var line = list_buffer.cursor_line (out column);
        if (in_code_block (line)) {return false;}
        var text = list_buffer.line_text (line);
        var item = Md.parse (text);
        if (item.kind == Md.Kind.NONE || column < item.prefix_length ()) {return false;}

        buffer.begin_user_action ();
        if (shift) {
            // A new line in the same item, lined up under its text
            buffer.insert_at_cursor ("\n" + string.nfill (item.prefix_length (), ' '), -1);
        } else if (item.rest.strip () == "" && column == text.char_count ()) {
            // Enter on an empty item: out one level, or out of the list
            if (item.indent.length > 0) {
                var step = int.min (item.indent.length, Md.indent_step (item));
                list_buffer.replace_line (line, item.indent.substring (step) + item.marker);
            } else {
                list_buffer.replace_line (line, "");
            }
        } else {
            buffer.insert_at_cursor ("\n" + item.indent + Md.next_marker (item), -1);
            if (item.kind == Md.Kind.NUMBER) {
                list_buffer.apply_edits (Md.renumber (list_buffer.lines (), line + 1));
            }
        }
        buffer.end_user_action ();
        scroll_mark_onscreen (buffer.get_insert ());
        return true;
    }

    private bool on_backspace () {
        if (has_selection ()) {return false;}
        int column;
        var line = list_buffer.cursor_line (out column);
        var item = Md.parse (list_buffer.line_text (line));
        if (item.kind == Md.Kind.NONE || column != item.prefix_length ()) {return false;}

        // Right after the marker: remove the marker, keep the text
        Gtk.TextIter start;
        buffer.get_iter_at_line (out start, line);
        var offset = start.get_offset () + item.indent.char_count ();
        buffer.begin_user_action ();
        list_buffer.replace_range (offset, offset + item.marker.char_count (), "");
        if (item.kind == Md.Kind.NUMBER) {
            list_buffer.apply_edits (Md.renumber (list_buffer.lines (), line + 1));
        }
        buffer.end_user_action ();
        return true;
    }

    private bool on_tab (bool outdent) {
        Gtk.TextIter a, b;
        buffer.get_selection_bounds (out a, out b);
        var first = a.get_line ();
        var last = b.get_line ();
        if (last > first && b.starts_line ()) {last--;}

        var any = false;
        for (var l = first; l <= last; l++) {
            if (Md.parse (list_buffer.line_text (l)).kind != Md.Kind.NONE) {any = true;}
        }
        if (!any) {return false;}

        buffer.begin_user_action ();
        for (var l = first; l <= last; l++) {
            var text = list_buffer.line_text (l);
            var item = Md.parse (text);
            if (item.kind == Md.Kind.NONE) {continue;}
            Gtk.TextIter start;
            buffer.get_iter_at_line (out start, l);
            var offset = start.get_offset ();
            var step = Md.indent_step (item);
            if (outdent) {
                var remove = int.min (item.indent.length, step);
                if (remove > 0) {list_buffer.replace_range (offset, offset + remove, "");}
            } else {
                list_buffer.replace_range (offset, offset, string.nfill (step, ' '));
            }
        }
        for (var l = first; l <= last; l++) {
            list_buffer.apply_edits (Md.renumber (list_buffer.lines (), l));
        }
        buffer.end_user_action ();
        return true;
    }

    /* ------------------------------------------------------------------ */
    /* Actions: shortcuts and the formatting bar                           */
    /* ------------------------------------------------------------------ */

    /**
     * The lines a line-wise action works on: the selected ones, or the cursor's
     */
    private void selected_lines (out int first, out int last) {
        Gtk.TextIter a, b;
        buffer.get_selection_bounds (out a, out b);
        first = a.get_line ();
        last = b.get_line ();
        if (last > first && b.starts_line ()) {last--;}
    }

    /**
     * Replaces lines first..last with new ones, as one undo step, cursor at the end
     */
    private void replace_lines (int first, int last, string[] lines) {
        Gtk.TextIter a, b;
        buffer.get_iter_at_line (out a, first);
        buffer.get_iter_at_line (out b, last);
        if (!b.ends_line ()) {b.forward_to_line_end ();}
        var start = a.get_offset ();
        buffer.begin_user_action ();
        list_buffer.replace_range (start, b.get_offset (), string.joinv ("\n", lines));
        buffer.end_user_action ();
        buffer.get_iter_at_line (out b, last);
        if (!b.ends_line ()) {b.forward_to_line_end ();}
        buffer.place_cursor (b);
        grab_focus ();
    }

    private string[] get_lines (int first, int last) {
        string[] lines = {};
        for (var l = first; l <= last; l++) {lines += list_buffer.line_text (l);}
        return lines;
    }

    public void toggle_list () {
        int first, last;
        selected_lines (out first, out last);
        replace_lines (first, last, Md.toggle_bullets (get_lines (first, last)));
    }

    public void toggle_numbers () {
        int first, last;
        selected_lines (out first, out last);
        replace_lines (first, last, Md.toggle_numbers (get_lines (first, last)));
    }

    public void toggle_task () {
        int first, last;
        selected_lines (out first, out last);
        string[] lines = {};
        foreach (var l in get_lines (first, last)) {lines += Md.toggle_task (l);}
        replace_lines (first, last, lines);
    }

    private void heading (int level) {
        int first, last;
        selected_lines (out first, out last);
        string[] lines = {};
        foreach (var l in get_lines (first, last)) {lines += Md.toggle_heading (l, level);}
        replace_lines (first, last, lines);
    }

    private void action_h1 () {heading (1);}
    private void action_h2 () {heading (2);}
    private void action_h3 () {heading (3);}

    /**
     * The heading button: large, medium, small, normal, large...
     */
    private void action_heading () {
        int first, last;
        selected_lines (out first, out last);
        var line = list_buffer.line_text (first);
        var level = 0;
        while (level < line.length && line[level] == '#') {level++;}
        if (level >= 3) {
            heading (level);   // pressing its own level again removes it
        } else {
            heading (level + 1);
        }
    }

    private void wrap (string mark) {
        Gtk.TextIter a, b;
        buffer.get_selection_bounds (out a, out b);
        if (a.get_line () != b.get_line ()) {
            // Across lines: just put the marks around the selection
            buffer.begin_user_action ();
            var end = b.get_offset ();
            var start = a.get_offset ();
            list_buffer.replace_range (end, end, mark);
            list_buffer.replace_range (start, start, mark);
            buffer.end_user_action ();
            grab_focus ();
            return;
        }
        var line = a.get_line ();
        var text = list_buffer.line_text (line);
        int new_start, new_end;
        var result = Md.toggle_wrap (text, mark, a.get_line_offset (), b.get_line_offset (),
                                     out new_start, out new_end);
        buffer.begin_user_action ();
        list_buffer.replace_line (line, result);
        buffer.end_user_action ();
        Gtk.TextIter s, e;
        buffer.get_iter_at_line_offset (out s, line, new_start);
        buffer.get_iter_at_line_offset (out e, line, new_end);
        buffer.select_range (s, e);
        grab_focus ();
    }

    private void action_bold () {wrap ("**");}
    private void action_italic () {wrap ("*");}
    private void action_strike () {wrap ("~~");}
    private void action_code () {wrap ("`");}

    private void action_link () {
        get_clipboard ().read_text_async.begin (null, (obj, res) => {
            string? clip = null;
            try {
                clip = get_clipboard ().read_text_async.end (res);
            } catch (Error e) {}

            Gtk.TextIter a, b;
            buffer.get_selection_bounds (out a, out b);
            var selected = buffer.get_slice (a, b, true);
            int cursor;
            var link = Md.make_link (selected, clip, out cursor);
            var start = a.get_offset ();
            buffer.begin_user_action ();
            list_buffer.replace_range (start, b.get_offset (), link);
            buffer.end_user_action ();
            Gtk.TextIter c;
            buffer.get_iter_at_offset (out c, start + cursor);
            buffer.place_cursor (c);
            grab_focus ();
        });
    }

    private void action_insert (SimpleAction action, Variant? param) {
        if (param == null || !editable) {return;}
        buffer.begin_user_action ();
        buffer.delete_selection (true, true);
        buffer.insert_at_cursor (param.get_string (), -1);
        buffer.end_user_action ();
        scroll_mark_onscreen (buffer.get_insert ());
    }

    private void action_superscript () {raise_or_lower (true);}
    private void action_subscript () {raise_or_lower (false);}

    /**
     * The character just before the cursor goes up (or down); pressed again, it comes
     * back. x2 then Ctrl+Shift+P gives x². A character Unicode has no form for: a bell.
     */
    private void raise_or_lower (bool up) {
        if (!editable) {return;}
        Gtk.TextIter end;
        buffer.get_iter_at_mark (out end, buffer.get_insert ());
        var start = end;
        if (!start.backward_char ()) {
            error_bell ();
            return;
        }
        var c = start.get_char ();
        var swapped = Scripts.plain (c, up);
        if (swapped == 0) {swapped = Scripts.convert (c, up);}
        if (swapped == 0) {
            error_bell ();
            return;
        }
        buffer.begin_user_action ();
        buffer.delete (ref start, ref end);
        buffer.insert (ref start, swapped.to_string (), -1);
        buffer.end_user_action ();
    }

    private void action_date () {
        var date = new DateTime.now_local ().format ("%Y-%m-%d");
        buffer.begin_user_action ();
        buffer.delete_selection (true, true);
        buffer.insert_at_cursor (date, -1);
        buffer.end_user_action ();
        grab_focus ();
    }

    /**
     * Removes the ticked checkboxes. One undo step, so Ctrl+Z brings them back.
     */
    private void action_clear_done () {
        var cleared = Md.clear_done (buffer.text);
        if (cleared == buffer.text) {return;}
        Gtk.TextIter a, b;
        buffer.get_bounds (out a, out b);
        buffer.begin_user_action ();
        buffer.delete (ref a, ref b);
        buffer.get_start_iter (out a);
        buffer.insert (ref a, cleared, -1);
        buffer.end_user_action ();
        grab_focus ();
    }

    /**
     * sandbranch: a locked note: no typing, no formatting, no ticking boxes
     */
    public void set_locked (bool locked) {
        editable = !locked;
        cursor_visible = !locked;
        foreach (var name in actions.list_actions ()) {
            ((SimpleAction) actions.lookup_action (name)).set_enabled (!locked);
        }
    }

    private void action_move_up () {move_lines (true);}
    private void action_move_down () {move_lines (false);}

    /**
     * Moves the cursor's line, or the selected lines, one block up or down. The
     * selection moves with them, numbered lists are renumbered, one undo step.
     */
    private void move_lines (bool up) {
        if (!editable) {return;}
        int first, last;
        selected_lines (out first, out last);
        Gtk.TextIter a, b;
        buffer.get_selection_bounds (out a, out b);
        int a_line = a.get_line (), a_col = a.get_line_offset ();
        int b_line = b.get_line (), b_col = b.get_line_offset ();

        int lo, hi, start, end;
        var moved = Md.move_lines (list_buffer.lines (), first, last, up,
                                   out lo, out hi, out start, out end);
        if (moved == null) {
            error_bell ();
            return;
        }
        var shift = start - first;

        Gtk.TextIter from, to;
        buffer.get_iter_at_line (out from, lo);
        buffer.get_iter_at_line (out to, hi);
        if (!to.ends_line ()) {to.forward_to_line_end ();}
        buffer.begin_user_action ();
        list_buffer.replace_range (from.get_offset (), to.get_offset (), string.joinv ("\n", moved));
        // The moved lines and the ones they passed may both be in a numbered list
        list_buffer.apply_edits (Md.renumber (list_buffer.lines (), start));
        list_buffer.apply_edits (Md.renumber (list_buffer.lines (), up ? end + 1 : lo));
        buffer.end_user_action ();

        Gtk.TextIter s, e;
        buffer.get_iter_at_line_offset (out s, a_line + shift, int.min (a_col, line_length (a_line + shift)));
        buffer.get_iter_at_line_offset (out e, b_line + shift, int.min (b_col, line_length (b_line + shift)));
        buffer.select_range (e, s);
        scroll_mark_onscreen (buffer.get_insert ());
    }

    private int line_length (int line) {
        return list_buffer.line_text (line).char_count ();
    }

    ~TextView () {
        //debug ("Destroyed");
    }
}
