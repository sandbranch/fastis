#
#   TESTS
#

#========================
# Linter and Appstream stuff

vala_linter = find_program('io.elementary.vala-lint', required: false)
if vala_linter.found()
    test('lint',
        vala_linter,
        args: [meson.project_source_root() / 'src'],
        is_parallel: true)
endif

compile_schemas = find_program('glib-compile-schemas', required: false)
if compile_schemas.found()
    test('schema',
        compile_schemas,
        args: ['--strict', '--dry-run', meson.project_source_root() / 'data'],
        is_parallel: true)
endif

# Windows cares not for Appstream
if appstream
    desktop_utils = find_program('desktop-file-validate', required: false)
    if desktop_utils.found()
        test('desktop',
            desktop_utils,
            args: [desktop_file],
            is_parallel: true)
    endif

    appstreamcli = find_program('appstreamcli', required: false)
    if appstreamcli.found()
        test('metainfo',
            appstreamcli,
            args: ['validate', '--pedantic', '--no-net', '--explain', appstream_file],
            is_parallel: true)
    endif
endif


#========================
# Services

unit_tests = {
    'RandomBag': files (
        meson.project_source_root() + '/src/Objects/Themes.vala',
        meson.project_source_root() + '/src/Services/RandomBag.vala',
    ),
    'Markdown': files (
        meson.project_source_root() + '/src/Utils/Markdown.vala',
    ),
    'Scripts': files (
        meson.project_source_root() + '/src/Utils/Scripts.vala',
    ),
}

test_deps = [
        dependency('gee-0.8'),
        dependency('gobject-2.0'),
        #dependency('json-glib-1.0'),
    ]

foreach name, t_sources : unit_tests
    test(
        name,
        executable(
            name,
            name + '.test.vala',
            vala_args: '--define=DEVEL',
            sources: t_sources,
            dependencies: test_deps)
        )
endforeach