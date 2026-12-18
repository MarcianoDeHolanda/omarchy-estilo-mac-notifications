# Estilo Mac Notifications

A bar widget that shows recent Omarchy notifications in expandable groups.

![Desktop preview of Estilo Mac Notifications](preview.png)

## Install

Requires Omarchy 4.6.1 or newer. Tested against Omarchy 4.6.1.

```sh
omarchy plugin add https://github.com/MarcianoDeHolanda/omarchy-estilo-mac-notifications.git --enable
```

## Usage

Open the bell in the bar to browse recent notifications and their history. This plugin reads Omarchy's local notification history and stores dismissals locally. It can open or edit Omarchy screenshots from notifications when the matching action is available.

## Disable or remove

```sh
omarchy plugin disable notta.estilo-mac-notifications
# Or uninstall it
omarchy plugin remove notta.estilo-mac-notifications
```

[Estilo Mac theme](https://github.com/MarcianoDeHolanda/omarchy-estilo-mac-theme) · [MIT License](LICENSE)

## Preview credit

The preview wallpaper is [Snowy mountain peaks under a pink sky by Diego PH](https://unsplash.com/photos/snowy-mountain-peaks-under-pink-sky-VmRxRz0gD_s), available under the [Unsplash License](https://unsplash.com/license). The preview uses demo content.

The deck placement uses a local copy of [Omarchy’s notification layout](https://github.com/omacom/omarchy/blob/quattro/shell/plugins/notifications/Layout.js) under the MIT License. Screenshot actions use Python 3 and Omarchy’s screenshot tooling.
