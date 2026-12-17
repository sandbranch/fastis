project(
    'fastis',
    ['c', 'vala'],        # The floor is vala
    license: 'GPL-3.0-or-later',
    version: '26.12',               # YY.0M[.MICRO] (Calendar Versioning https://calver.org/)
    meson_version: '>= 1.1'         # Use meson.option instead of meson_options.txt
    )

app_name = meson.project_name()
app_version = meson.project_version()
nicename = 'Fästis'
publisher = 'sandbranch'

# sandbranch: our own app, based on Jorts (codeberg.org/elly-code/jorts)
app_id = 'io.github.sandbranch.Fastis'
app_path = '/io/github/sandbranch/Fastis'

#================================
# Preparation

prefix = get_option('prefix')
datadir = get_option('datadir')

development = get_option('development')
if development
  app_id +=  '.devel'
  app_path +=  '-devel'
  add_project_arguments('--define=DEVEL', language: 'vala')

endif

gnome = import('gnome')
i18n = import('i18n')
add_project_arguments(
    '-DGETTEXT_PACKAGE="@0@"'.format (app_id),           # 
    '-DG_LOG_DOMAIN="@0@"'.format (app_id),              # Dev builds add the app_id to G_MESSAGES_DEBUG
    '-w',                                                       # Because of Vala we get ten thousand warnings we can do nothing about
    language:'c'
    )


# Play nice with clang
# https://gitlab.gnome.org/GNOME/vala/-/issues/1413#note_1707480
if meson.get_compiler ('c').get_id () == 'clang'
    add_project_arguments('-Wno-incompatible-function-pointer-types', language: 'c')
endif


#================================
# Cool icon variants
# Colors from https://elementary.io/brand

icon_variant = get_option('icon_variant')

if icon_variant == 'halloween'
    add_project_arguments('--define=HALLOWEEN', language: 'vala')
    BRANDING_LIGHT = '#ffa154'
    BRANDING_DARK = '#f37329'


else
    add_project_arguments('--define=DEFAULT', language: 'vala')
    BRANDING_LIGHT = '#64baff'
    BRANDING_DARK = '#3689e6'

endif


#================================
# sandbranch: Linux only (upstream's Windows and Android port paths removed)
appstream = true

#================================
# Add subfolders for Meson to look

config_data = configuration_data(
    {
        'APP_NAME': app_name,
        'APP_ID': app_id,
        'APP_PATH': app_path,
        'APP_VERSION': app_version,
        'NICENAME': nicename,
        'PUBLISHER': publisher,
        'LOCALEDIR': prefix / get_option('localedir'),
        'BRANDING_LIGHT': BRANDING_LIGHT,
        'BRANDING_DARK': BRANDING_DARK
        }
    )

subdir('po')
subdir('data')
subdir('src')
subdir('tests')

# sandbranch: GNOME Shell extension that remembers and restores note positions (Wayland)
install_data(
    'gnome-shell-extension' / 'metadata.json',
    'gnome-shell-extension' / 'extension.js',
    install_dir: datadir / 'gnome-shell' / 'extensions' / 'fastis-positions@sandbranch.github.io'
    )

if get_option('doc')
  subdir('docs')
endif

gnome.post_install(
    glib_compile_schemas: true,
    gtk_update_icon_cache: true,
    update_desktop_database: true
    )
