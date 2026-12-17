#
#   ICONS
#

#========================
# Install our icons in all the required sizes
# "variant" variable has been declared earlier in the base meson
icon_sizes = ['16', '24', '32', '48', '64', '128']

foreach i : icon_sizes
    install_data(
        icon_variant / 'hicolor' / i + '.png',
        install_dir: datadir / 'icons' / 'hicolor' / i + 'x' + i / 'apps',
        rename: app_id + '.png'
        )

    install_data(
        icon_variant / 'hicolor@2' / i + '@2.png',
        install_dir: datadir / 'icons' / 'hicolor' / i + 'x' + i + '@2' / 'apps',
        rename: app_id + '.png'
        )

endforeach

install_data(
    icon_variant / 'scalable.svg',
    install_dir: datadir / 'icons' / 'hicolor' / 'scalable' / 'apps',     # sandbranch: inside hicolor, so themes find it
    rename: app_id + '.svg'
    )

# sandbranch: monochrome symbol for the tray icon
install_data(
    'jorts-symbolic.svg',
    install_dir: datadir / 'icons' / 'hicolor' / 'symbolic' / 'apps',
    rename: app_id + '-symbolic.svg'
    )
