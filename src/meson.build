#
# Sources
#

#================================
# Config.vala allows us to set variables in Meson, for the Vala app to use later

config_file = configure_file(
    input: 'Config.vala.in',
    output: '@BASENAME@',
    configuration: config_data
)

#================================
dependencies = [
        dependency('gtk4', version: '>=4.14'),          # Because of working on oldbuntu.  Should be 4.16: var(--prop) css notation for theming
        dependency('libadwaita-1'),                    # sandbranch: instead of granite-7, follow the desktop's style
        dependency('gee-0.8'),
        dependency('gobject-2.0'),
        dependency('json-glib-1.0'),
        dependency('libsoup-3.0'),                      # sandbranch: Nextcloud Notes sync
        dependency('libsecret-1'),                      # sandbranch: app password in the keyring
        dependency('gtksourceview-5'),                  # sandbranch: the text view, for spell checking
        dependency('libspelling-1'),                    # sandbranch: spell checking
        meson.get_compiler('vala').find_library('posix'),     # sandbranch: getpid for the tray icon's bus name
    ]

#================================
sources = files (
    'Interfaces' / 'Zoomable.vala',

    'Objects' / 'ZoomType.vala',
    'Objects' / 'Zoom.vala',
    'Objects' / 'Themes.vala',
    'Objects' / 'NoteData.vala',

    'Utils' / 'Random.vala',
    'Utils' / 'Plain.vala',

    'Services' / 'RandomBag.vala',
    'Services' / 'Settings.vala',
    'Services' / 'Storage.vala',
    'Services' / 'NoteManager.vala',
    'Services' / 'ScribblyController.vala',
    'Services' / 'ColorController.vala',
    'Services' / 'TrayIcon.vala',
    'Services' / 'Positions.vala',
    'Services' / 'NextcloudSync.vala',
    'Services' / 'SearchProvider.vala',
    'Services' / 'Attachments.vala',
    'Services' / 'GlobalShortcut.vala',
    'Utils' / 'Welcome.vala',
    'Utils' / 'Markdown.vala',
    'Utils' / 'Scripts.vala',
    'Widgets' / 'FormatBar.vala',

    'Widgets' / 'EditableLabel.vala',
    'Widgets' / 'HyperTextView.vala',
    'Widgets' / 'TextView.vala',
    'Widgets' / 'ActionBar.vala',
    'Widgets' / 'TextBuffer.vala',
    'Widgets' / 'ZoomedWindow.vala',

    'Widgets' / 'PopoverWidgets' / 'ColorPill.vala',
    'Widgets' / 'PopoverWidgets' / 'ColorBox.vala',
    'Widgets' / 'PopoverWidgets' / 'MonospaceBox.vala',
    'Widgets' / 'PopoverWidgets' / 'ZoomBox.vala',
    'Widgets' / 'PopoverWidgets' / 'NoteActionsBox.vala',
    'Widgets' / 'PopoverWidgets' / 'ReminderBox.vala',
    'Widgets' / 'PopoverWidgets' / 'GroupBox.vala',
    'Widgets' / 'PopoverWidgets' / 'CharacterPopover.vala',
    'Widgets' / 'PopoverWidgets' / 'Kaomoji.vala',
    'Widgets' / 'PreferencesWidgets' / 'SettingsBox.vala',
    'Widgets' / 'Popover.vala',

    'Views' / 'PreferencesView.vala',
    'Views' / 'NoteView.vala',

    'Windows' / 'PreferenceWindow.vala',
    'Windows' / 'StickyNoteWindow.vala',

    'Constants.vala',
    'main.vala',
    'Application.vala',
)


#================================
# sandbranch: Linux only. Autostart writes an XDG autostart entry, no libportal.
sources += files('Services' / 'Autostart.vala')
dependencies += dependency('gio-unix-2.0')

#================================
# There it is. The exe. The cause of all this mess.

executable(
    app_id,
    gresource,
    config_file,
    sources,
    dependencies: dependencies,
    install : true
)

# sandbranch: a short name for the command line, e.g. "fastis --toggle" for a shortcut
install_symlink('fastis', pointing_to: app_id, install_dir: get_option('bindir'))
