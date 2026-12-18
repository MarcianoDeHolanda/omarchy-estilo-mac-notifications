# Estilo Mac Notifications

A bar widget that shows recent Omarchy notifications in expandable groups.

![The notification center with a collapsed app stack on the left and the expanded stack on the right](preview.png)

## Install

Requires Omarchy 4.6.1 or newer. Tested against Omarchy 4.6.1.

```sh
omarchy plugin add https://github.com/MarcianoDeHolanda/omarchy-estilo-mac-notifications.git --enable
```

## Usage

Open the bell in the bar to see a translucent notification center. The newest notification in each app stack appears on top. Click the stack to reveal its individual cards, then choose **Show less** to fold it back. This plugin reads Omarchy's local notification history and stores dismissals locally. It can open or edit Omarchy screenshots from notifications when the matching action is available.

## Disable or remove

```sh
omarchy plugin disable notta.estilo-mac-notifications
# Or uninstall it
omarchy plugin remove notta.estilo-mac-notifications
```

[Estilo Mac theme](https://github.com/MarcianoDeHolanda/omarchy-estilo-mac-theme) · [MIT License](LICENSE)

## Preview credit

The preview wallpaper is [Mountain peak emerging from soft clouds at dawn by Pascal Debrunner](https://unsplash.com/photos/mountain-peak-emerging-from-soft-clouds-at-dawn-3jacF_oRSQA), available under the [Unsplash License](https://unsplash.com/license). The preview uses demo content.

The panel is based on Omarchy’s [PopupCard](https://github.com/omacom/omarchy/blob/quattro/shell/Ui/PopupCard.qml). The stack layout adapts [Omarchy’s notification layout](https://github.com/omacom/omarchy/blob/quattro/shell/plugins/notifications/Layout.js) under the MIT License. Screenshot actions use Python 3 and Omarchy’s screenshot tooling.
