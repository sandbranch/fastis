#
#   METADATA
#

#========================
# GRESOURCE

gresource_file = configure_file(
    input: app_name + '.gresource.xml.in',
    output: app_id + '.gresource.xml',
    configuration: config_data,
    )

gresource = gnome.compile_resources(
    'gresource',
    gresource_file,
    source_dir: '.'
    )


#========================
# GSCHEMA

gschema_file = configure_file(
    input: app_name + '.gschema.xml.in',
    output: app_id + '.gschema.xml',
    configuration: config_data,
)

install_data(
    gschema_file,
    install_dir: datadir / 'glib-2.0' / 'schemas'
    )


#========================
# SEARCH PROVIDER (sandbranch): typing in GNOME's Activities finds notes

search_provider_file = configure_file(
    input: app_name + '.search-provider.ini.in',
    output: app_id + '.search-provider.ini',
    configuration: config_data,
)

install_data(
    search_provider_file,
    install_dir: datadir / 'gnome-shell' / 'search-providers'
    )


# Lets GNOME Shell start Fästis for a search when it is not running. Started that way,
# Fästis loads the notes without showing them (Application.startup).
configure_file(
    input: app_name + '.service.in',
    output: app_id + '.service',
    configuration: {
        'APP_ID': app_id,
        'BINDIR': get_option('prefix') / get_option('bindir'),
    },
    install_dir: datadir / 'dbus-1' / 'services'
    )


#========================
# ICONS
subdir('icons')


#========================
# FONTS
subdir('fonts')


#========================
# DESKTOP
# Inject some variables into the desktop file before merging in the translations

if not appstream
    subdir_done()
endif

desktop_file_in = configure_file(
    input: app_name + '.desktop.in.in',
    output: app_id + '.desktop.in',
    configuration: config_data,
    )

desktop_file = i18n.merge_file(
    input: desktop_file_in,
    output: app_id + '.desktop',
    po_dir: meson.project_source_root() / 'po',
    type: 'desktop',
    install: true,
    install_dir: datadir / 'applications',
    )


#========================
# METAINFO
# Inject some variables into the metainfo file before merging in the translations

appstream_file_in = configure_file(
    input: app_name + '.metainfo.xml.in.in',
    output: app_id + '.metainfo.xml.in',
    configuration: config_data,
    )

appstream_file = i18n.merge_file(
    input: appstream_file_in,
    output: app_id + '.metainfo.xml',
    po_dir: meson.project_source_root() / 'po',
    type: 'xml',
    install: true,
    install_dir: datadir / 'metainfo',
    )
