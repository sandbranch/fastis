/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: characters that are hard to type: arrows, maths signs, Greek letters,
 * marks, typographic quotes and currencies (kaomoji are in the emoji picker). A click puts one at the
 * cursor; the popover stays open, so several can go in a row. The recently used ones
 * come first.
 */
public class Jorts.CharacterPopover : Gtk.Popover {

    const int RECENT_MAX = 16;

    private struct Group {
        string symbol;
        string name;
        string chars;     // separated by spaces
        bool wide;        // kaomoji: fewer per row
    }

    private Gtk.FlowBox recent_box;
    private Gtk.Box recent_section;

    construct {
        Group[] groups = {
            {"→", _("Arrows"), "← → ↑ ↓ ↔ ↕ ⇐ ⇒ ⇔ ⇑ ⇓ ↖ ↗ ↘ ↙ ↩ ↪ ↺ ↻ ⟵ ⟶ ➜ ⤴ ⤵", false},
            {"±", _("Maths"), "± × ÷ · ≈ ≠ ≡ ≤ ≥ ≪ ≫ ∞ √ ∛ ∑ ∏ ∫ ∂ ∆ ∇ ° ′ ″ ‰ ½ ⅓ ⅔ ¼ ¾ ⁰ ¹ ² ³ ⁴ ⁿ ₀ ₁ ₂ ₃ ₄ ∈ ∉ ∩ ∪ ⊂ ⊃ ⊆ ⊇ ∅ ∀ ∃ ¬ ∧ ∨ ⊕ ∴ ∵ ∝", false},
            {"α", _("Greek"), "α β γ δ ε ζ η θ ι κ λ μ ν ξ ο π ρ σ ς τ υ φ χ ψ ω Γ Δ Θ Λ Ξ Π Σ Φ Ψ Ω", false},
            {"✓", _("Marks and symbols"), "✓ ✔ ✗ ✘ ☐ ☑ ☒ • ◦ ‣ ★ ☆ ♥ ♡ ♦ ♣ ♠ ● ○ ■ □ ▲ △ ▼ ▽ ◆ ◇ ☜ ☞ ✎ ✂ ☎ ⌛ ⚠ ☀ ☁ ☂ ❄ ♪ ♫ ⚡ ⌘ ⌥ ⇧ ⏎ ⌫", false},
            {"“", _("Quotes and typography"), "“ ” ‘ ’ „ ‚ « » ‹ › … ¶ § † ‡ © ® ™ № ¿ ¡ ¦ ‖", false},
            {"€", _("Currencies"), "€ £ $ ¥ ¢ ₹ ₽ ₩ ₺ ₪ ₫ ₴ ₿ ¤", false},
            {"x²", _("Superscript (or Ctrl+Shift+P after a character)"), Scripts.all (true), false},
            {"x₂", _("Subscript (or Ctrl+Shift+B after a character)"), Scripts.all (false), false},
        };

        var content = new Gtk.Box (Gtk.Orientation.VERTICAL, 6) {
            margin_top = 6, margin_bottom = 6, margin_start = 6, margin_end = 6
        };

        // Recently used
        recent_box = flow (false);
        recent_section = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
        var recent_label = new Gtk.Label (_("Recently used")) {halign = Gtk.Align.START};
        recent_label.add_css_class ("caption-heading");
        recent_label.add_css_class ("dim-label");
        recent_section.append (recent_label);
        recent_section.append (recent_box);
        recent_section.append (new Gtk.Separator (Gtk.Orientation.HORIZONTAL));
        content.append (recent_section);

        // One page per group, chosen by a row of buttons
        var stack = new Gtk.Stack () {
            transition_type = Gtk.StackTransitionType.CROSSFADE,
            vhomogeneous = false
        };
        var tabs = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0) {homogeneous = true};
        tabs.add_css_class ("linked");
        Gtk.ToggleButton? first = null;
        foreach (var group in groups) {
            var box = flow (group.wide);
            foreach (var c in group.chars.split (" ")) {
                if (c != "") {box.append (char_button (c));}
            }
            var scrolled = new Gtk.ScrolledWindow () {
                child = box,
                hscrollbar_policy = Gtk.PolicyType.NEVER,
                propagate_natural_height = true,
                max_content_height = 210
            };
            stack.add_named (scrolled, group.name);

            var tab = new Gtk.ToggleButton.with_label (group.symbol) {tooltip_text = group.name};
            if (first == null) {
                first = tab;
                tab.active = true;
            } else {
                tab.group = first;
            }
            var name = group.name;
            tab.toggled.connect (() => {if (tab.active) {stack.visible_child_name = name;}});
            tabs.append (tab);
        }
        content.append (tabs);
        content.append (stack);

        child = content;
        add_css_class ("charcard");
        width_request = 300;
        show.connect (fill_recent);
    }

    private Gtk.FlowBox flow (bool wide) {
        return new Gtk.FlowBox () {
            selection_mode = Gtk.SelectionMode.NONE,
            homogeneous = !wide,
            min_children_per_line = wide ? 2 : 8,
            max_children_per_line = wide ? 3 : 8,
            row_spacing = 0,
            column_spacing = 0
        };
    }

    private Gtk.Button char_button (string c) {
        var b = new Gtk.Button.with_label (c) {
            has_frame = false,
            focus_on_click = false,
            tooltip_text = c.char_count () == 1 ? "U+%04X".printf (c.get_char ()) : null
        };
        b.clicked.connect (() => {insert (c);});
        return b;
    }

    private void insert (string c) {
        activate_action (TextView.ACTION_PREFIX + TextView.ACTION_INSERT, "s", c);
        string[] recent = {c};
        foreach (var r in Application.settings.get_strv (KEY_RECENT_CHARS)) {
            if (r != c && recent.length < RECENT_MAX) {recent += r;}
        }
        Application.settings.set_strv (KEY_RECENT_CHARS, recent);
    }

    private void fill_recent () {
        Gtk.Widget? w;
        while ((w = recent_box.get_first_child ()) != null) {recent_box.remove (w);}
        var recent = Application.settings.get_strv (KEY_RECENT_CHARS);
        foreach (var c in recent) {recent_box.append (char_button (c));}
        recent_section.visible = recent.length > 0;
    }
}
