# Formatting in Fästis: review and proposal

Written 2026-12-17 for David to decide on. **Decided the same day and built**
(answers in section 5).

The aim: notes stay simple and distraction free. Formatting comes in three
layers, from always there to on request:

1. **Keyboard shortcuts** that always work, with no buttons in the way.
2. **Format as you type**, only for the few things people already expect
   (like `* ` starting a bullet list), each one undone by a single Ctrl+Z.
3. **A fold-out toolbar**, hidden until asked for, for things better done on
   purpose than automatically.

Underneath, a note is always plain Markdown text, so it looks right in
Nextcloud Notes on the web, Android, iOS and Iotas.

## 1. What is there today

Fästis (from Jorts) already has:

- Links and e-mail addresses detected and underlined; Ctrl+click opens them.
- A bullet list button and Shift+F12. Enter continues a list, Backspace on a
  bare `- ` removes it, wrapped lines hang-indent under the text.
- Monospace for the whole note (Ctrl+M), zoom, emoji picker (Ctrl+.).

Missing or wrong:

- No bold, italic, headings, checkboxes or numbered lists: Markdown shows as
  raw characters.
- **Enter on an empty bullet adds yet another bullet** instead of ending the
  list. Every other app ends the list there. This should be fixed first.

Shortcuts already taken in Fästis: Ctrl+N, W, Shift+W, L (title), M, H, T, P,
Q, R, S, G, O, period, plus, minus, equal, 0. Free and relevant: Ctrl+B, I, K,
E, U, D, 1 to 9, and most Ctrl+Shift combinations.

## 2. What Nextcloud Notes supports

Checked in the source of Notes 6.1.2, Text 9.0.3 (Nextcloud 35), notes-android,
notes-ios and Iotas.

**Safe everywhere** (renders in all clients, survives every editor):
`#` headings, `**bold**`, `*italic*`, `~~strike~~`, `` `code` ``, fenced code
blocks, `> quote`, `- ` bullets, `- [ ]` / `- [x]` checkboxes, `1.` numbered
lists, links, pipe tables, `---` rules.

**Avoid writing**, even though some client shows it:

| Syntax | Why |
|---|---|
| `__x__` | underline in the web editor and the iOS editor, bold everywhere else |
| `_x_` | the web editor rewrites it to `*x*` |
| `==mark==`, `::: info`, footnotes, `<details>`, math | only the web editor shows them |
| `1)` lists, gaps in numbering, blank lines between list items | the web editor rewrites them |

Things worth knowing:

- **The web editor rewrites a note when someone edits it there** (Text is the
  default editor whenever the Text app is on; iOS and Android's "direct edit"
  use it too). It writes `*` for italic, `-` for new bullets, tight lists,
  renumbered lists and escaped special characters. If Fästis writes the same
  forms, a round trip through the web changes nothing.
- **The web editor turns `-- ` into an em dash** as you type (Text's
  typography rule; verified in `src/extensions/Typography.ts`). Fästis must not
  do that.
- **A single line break** shows as a new line on the web preview and Android,
  but as a space in Iotas and probably the iOS preview. Sticky notes are line
  based, so Fästis keeps line breaks as typed; nothing to do.
- **The title is the file name.** Fästis already sends its title field; the
  server renames the file to match.

## 3. Proposal

### How notes look (automatic, no input needed)

The text stays editable Markdown, styled lightly as you type:

- `**bold**` is bold, `*italic*` italic, `~~strike~~` struck through,
  `` `code` `` monospace with a faint background.
- `#`, `##`, `###` headings are larger and bold.
- `> quote` gets a bar and indent; `---` becomes a faint line.
- **The Markdown characters are dimmed, not hidden.** Hiding them (Obsidian's
  "live preview") makes the cursor jump over invisible characters, which is
  confusing in a small note. Dimmed markers read cleanly and stay honest.
- Checkboxes `- [ ]` are drawn as real, clickable boxes; ticking writes `[x]`
  and strikes the line through, faintly.
- Bullets keep their hanging indent.
- Code blocks and tables are shown monospace, nothing more.
- Images are not shown; they stay as links.

### Layer 1: keyboard shortcuts (always on)

Chosen from what most apps use, and from Iotas (the GNOME app for Nextcloud
Notes) where it does not clash with Fästis.

| Keys | Does | Used by |
|---|---|---|
| Ctrl+B | bold (wraps selection, or the word at the cursor; again to remove) | everyone |
| Ctrl+I | italic | everyone |
| Ctrl+K | link: selection becomes `[text](url)`, a URL on the clipboard is used | GDocs, Word, Notion, Iotas |
| Ctrl+Shift+X | strikethrough | Slack, Iotas |
| Ctrl+E | inline code | Notion |
| Ctrl+1, 2, 3 | heading level; again to make it normal text | Typora, Iotas, Zim, Apostrophe |
| Ctrl+Shift+8 and Shift+F12 | bullet list on/off | GDocs, Slack (Shift+F12 is Jorts') |
| Ctrl+Shift+7 | numbered list on/off | GDocs, Slack |
| Ctrl+Shift+9 | checkbox: makes the line a checkbox, or ticks/unticks it | GDocs |
| Tab, Shift+Tab | indent or outdent a list item | everyone |
| Ctrl+Z | undoes the last automatic change on its own | Word |

Left free on purpose: **Ctrl+U**. Markdown has no underline, and `__` means
different things in different clients. (Iotas uses Ctrl+U for bullets; that
would surprise anyone with Word habits.)

### Layer 2: format as you type (on by default, can be turned off)

Only at the start of a line, only after the space that follows the marker,
never inside code. Each one is its own undo step, so Ctrl+Z right after brings
back exactly what was typed (the Word and Zotero answer to "I didn't want
that").

| Type | Becomes |
|---|---|
| `* ` or `+ ` or `- ` | bullet item, stored as `- ` (what every client writes) |
| `1. ` | numbered item |
| `[] ` or `[ ] ` | checkbox `- [ ] ` |
| `# ` to `### ` | heading (no change to the text, it just gets styled) |
| `> ` | quote (styled) |

On Enter and Backspace:

- **Enter** continues a bullet, number, checkbox or quote; a ticked box
  continues as an unticked one; numbers count up and the items after are
  renumbered.
- **Enter on an empty item ends the list** (in a nested list it first steps
  out one level). This is the fix for today's endless bullets.
- **Shift+Enter** gives a new line inside the item, without a new bullet.
- **Backspace** right after a marker removes the marker and keeps the text.

**Deliberately not automatic:** smart quotes, `--` to a dash, `(c)` to ©,
emoticons to emoji, auto-closing of `*`, `_` or brackets, `---` turned into
anything. Each of these breaks Markdown or code sooner or later, and the dash
one is exactly what you don't want.

A preference, "Format as I type", turns layer 2 off; shortcuts and styling
stay.

### Layer 3: the fold-out toolbar

A small chevron button on the bottom bar unfolds a second row below it, and
folds it away again. Whether it is open is remembered. The always-visible row
keeps the bullet button, as you asked.

Each button's tooltip shows its shortcut, so the toolbar also teaches the keys.
About eight buttons fit a narrow note:

1. **Bold, Italic, Strikethrough**
2. **Heading** (cycles large, medium, small, normal)
3. **Checkbox** and **Numbered list**
4. **Link**
5. **Clear done**: removes the ticked checkboxes from the note. The one thing
   a sticky to-do list really needs, and too destructive to ever do on its own.
6. **Insert date** (and Ctrl+Shift+D): today's date, for notes kept over time.

Candidates left out unless you want them: quote, code, horizontal rule, "move
done items to the bottom", "clear formatting".

### Things not offered at all

Underline, highlight, callouts, footnotes, tables (beyond showing them),
images, font or colour per word. They would either not survive Nextcloud or
turn a sticky note into a word processor.

## 4. How it would be built (for reference)

- Styling with GTK text tags from a small line-based Markdown scanner, run
  on the lines that changed, like Fästis already does for links. No new
  library. GtkSourceView 5 (Ubuntu 26.04 ships 5.18 with a Markdown
  highlighter built in) is the alternative, but its colours come from fixed
  style schemes, which fight the eleven note colours.
- All edits go through the text buffer as user actions, so undo works per
  change.
- What Fästis writes is always the "safe everywhere" form above, so a note
  edited in Fästis and then on the web comes back unchanged.

Suggested order: fix Enter on an empty bullet, then styling, then layer 1,
layer 2, layer 3.

## 5. Decisions (David, 2026-12-17)

1. `* ` typed at line start is stored as `- `: yes.
2. Bullets shown as a dimmed `-`: yes, no drawn dot.
3. Ctrl+U left unused: yes.
4. The fold-out toolbar list: as proposed.
5. "Format as I type" on by default: yes.

Built as proposed. Tests: `tests/Markdown.test.vala` (the rules) and
`fastis-debs/test-format` (23 typing cases on a virtual screen).
