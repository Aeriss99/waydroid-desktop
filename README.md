> **Waydroid Desktop (fork)**
>
> Branch `main` = Waydroid resmi tanpa perubahan. Branch `desktop-app` = tambahan buatan fork ini. / Branch `main` = unmodified official Waydroid. Branch `desktop-app` = this fork's addition.
>
> 🇮🇩 Fork ini menambahkan folder [`desktop/`](desktop/README.md): aplikasi yang menampilkan Waydroid di jendela desktop biasa (bar judul, minimize, X), khusus Ubuntu/Linux. Kode Waydroid asli tidak diubah. Proyek asli: [waydroid/waydroid](https://github.com/waydroid/waydroid). Cara pasang dan build: [desktop/README.md](desktop/README.md#bahasa-indonesia).
>
> 🇬🇧 This fork adds the [`desktop/`](desktop/README.md) folder: an app that shows Waydroid in a regular desktop window (title bar, minimize, close), Ubuntu/Linux only. The original Waydroid code is unmodified. Upstream project: [waydroid/waydroid](https://github.com/waydroid/waydroid). Install and build steps: [desktop/README.md](desktop/README.md#english).
>
> The original Waydroid README follows. / README asli Waydroid ada di bawah ini.

<img align="left" src="data/AppIcon.png" width="64">

# Waydroid

Waydroid uses a container-based approach to boot a full Android system on a
regular GNU/Linux system.

## Overview

Waydroid uses Linux namespaces (user, pid, uts, net, mount, ipc) to run a
full Android system in a container and provide Android applications on
any GNU/Linux-based platform.

The Android system inside the container has direct access to any needed hardware.

The Android runtime environment ships with a minimal customized Android system
image based on [LineageOS](https://lineageos.org/). The image is currently based
on Android 13.

## Install

See install instructions [here](https://docs.waydro.id/usage/install-on-desktops)

## Documentation

Our documentation can be found at [docs.waydro.id](https://docs.waydro.id)

## Reporting bugs

If you have found an issue with Waydroid, please [file a bug](https://github.com/Waydroid/waydroid/issues/new/choose).

## Get in Touch

If you want to get in contact with the developers please feel free to join the
*Waydroid* groups in [Matrix](https://matrix.to/#/#waydroid:matrix.org) or [Telegram](https://t.me/WayDroid).

Our website can be found at [waydro.id](https://waydro.id/)
