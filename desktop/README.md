# Waydroid Desktop

[Bahasa Indonesia](#bahasa-indonesia) · [English](#english)

---

## Bahasa Indonesia

Menampilkan Waydroid di dalam **jendela desktop biasa** di Ubuntu: ada bar judul dengan tombol minimize dan X, jendela bisa digeser, dan tidak memenuhi layar.

**Khusus Ubuntu/Linux** dengan sesi Wayland (sudah dicoba di Ubuntu 24.04, GNOME 46). Tidak untuk Windows atau macOS, karena Waydroid hanya bisa berjalan di Linux.

> **Sumber asli.** Repo ini adalah fork dari [Waydroid](https://github.com/waydroid/waydroid) (lisensi GPL-3.0). Kode Waydroid di repo ini **tidak diubah**. Tambahan dari fork ini hanya folder `desktop/`, berlisensi GPL-3.0 juga. Ini bukan proyek resmi Waydroid. Semua kredit untuk Waydroid tetap milik pengembang aslinya.

### Cara kerja

Aplikasi ini adalah compositor Wayland kecil (Qt Wayland Compositor). Aplikasi membuat socket Wayland sendiri bernama `waydroid-desktop-0`, lalu menjalankan `waydroid show-full-ui` dengan `WAYLAND_DISPLAY=waydroid-desktop-0`. Android menggambar ke socket itu, dan hasilnya tampil di dalam satu jendela.

### 1. Pasang Waydroid (dengan Google Play)

Perintah dari [dokumentasi resmi Waydroid](https://docs.waydro.id/usage/install-on-desktops):

```bash
sudo apt install curl ca-certificates -y
```

```bash
curl -s https://repo.waydro.id | sudo bash
```

```bash
sudo apt install waydroid -y
```

Unduh image Android dengan Google Play (sekitar 1 GB):

```bash
sudo waydroid init -s GAPPS
```

### 2. Pasang paket untuk build

```bash
sudo apt install git cmake build-essential qt6-base-dev qt6-declarative-dev qt6-wayland-dev qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtwayland-compositor qml6-module-qtqml qml6-module-qtqml-models qml6-module-qtqml-workerscript
```

### 3. Clone fork ini dan build

```bash
git clone https://github.com/Aeriss99/waydroid-desktop.git ~/Development/waydroid-desktop
```

```bash
cmake -S ~/Development/waydroid-desktop/desktop -B ~/Development/waydroid-desktop/desktop/build
```

```bash
cmake --build ~/Development/waydroid-desktop/desktop/build -j4
```

### 4. Jalankan

```bash
~/Development/waydroid-desktop/desktop/build/waydroid-desktop
```

Uji tanpa Waydroid (Kalkulator GNOME tampil di dalam jendela):

```bash
~/Development/waydroid-desktop/desktop/build/waydroid-desktop --test-client gnome-calculator
```

Pilihan lain: `--width 1600 --height 900`, `--no-stop` (tidak mematikan sesi saat jendela ditutup), `--help`.

### 5. Daftarkan Google Play (sekali saja)

Setelah Android menyala pertama kali, Google Play mungkin menolak karena perangkat "belum tersertifikasi". Ambil ID perangkat:

```bash
sudo waydroid shell -- sh -c 'ANDROID_RUNTIME_ROOT=/apex/com.android.runtime ANDROID_DATA=/data ANDROID_TZDATA_ROOT=/apex/com.android.tzdata ANDROID_I18N_ROOT=/apex/com.android.i18n sqlite3 /data/data/com.google.android.gsf/databases/gservices.db "select * from main where name = \"android_id\";"'
```

Salin angka setelah `android_id|`, masukkan di https://www.google.com/android/uncertified, tunggu beberapa menit, lalu mulai ulang Waydroid.

### Catatan

- Kalau sesi Waydroid sudah berjalan sebelum aplikasi ini dibuka, aplikasi **tidak** menghentikannya, supaya progres game aman. Simpan progres game, jalankan `waydroid session stop`, lalu buka aplikasi ini lagi.
- Tombol X meminta konfirmasi dulu, lalu menjalankan `waydroid session stop`.
- Status: prototipe tahap 1 (jendela, tombol minimize dan X, mouse dan keyboard). Menu samping (Home, Back, screenshot, volume, install APK) menyusul.

---

## English

Runs Waydroid inside a **regular desktop window** on Ubuntu, with a title bar, minimize and close buttons, and a movable window that does not fill the screen.

**Ubuntu/Linux only**, on a Wayland session (tested on Ubuntu 24.04, GNOME 46). Not for Windows or macOS, because Waydroid only runs on Linux.

> **Upstream.** This repository is a fork of [Waydroid](https://github.com/waydroid/waydroid) (GPL-3.0). The Waydroid code here is **unmodified**. The only addition in this fork is the `desktop/` folder, also GPL-3.0. This is not an official Waydroid project. All credit for Waydroid belongs to its original developers.

### How it works

The app is a small Wayland compositor built with Qt Wayland Compositor. It creates its own Wayland socket, `waydroid-desktop-0`, and starts `waydroid show-full-ui` with `WAYLAND_DISPLAY=waydroid-desktop-0`. Android draws to that socket, and the app shows the result inside one window.

### 1. Install Waydroid (with Google Play)

Commands from the [official Waydroid docs](https://docs.waydro.id/usage/install-on-desktops):

```bash
sudo apt install curl ca-certificates -y
```

```bash
curl -s https://repo.waydro.id | sudo bash
```

```bash
sudo apt install waydroid -y
```

Download the Android image with Google Play (about 1 GB):

```bash
sudo waydroid init -s GAPPS
```

### 2. Install build dependencies

```bash
sudo apt install git cmake build-essential qt6-base-dev qt6-declarative-dev qt6-wayland-dev qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtwayland-compositor qml6-module-qtqml qml6-module-qtqml-models qml6-module-qtqml-workerscript
```

### 3. Clone this fork and build

```bash
git clone https://github.com/Aeriss99/waydroid-desktop.git ~/Development/waydroid-desktop
```

```bash
cmake -S ~/Development/waydroid-desktop/desktop -B ~/Development/waydroid-desktop/desktop/build
```

```bash
cmake --build ~/Development/waydroid-desktop/desktop/build -j4
```

### 4. Run

```bash
~/Development/waydroid-desktop/desktop/build/waydroid-desktop
```

Test without Waydroid (GNOME Calculator appears inside the window):

```bash
~/Development/waydroid-desktop/desktop/build/waydroid-desktop --test-client gnome-calculator
```

Other options: `--width 1600 --height 900`, `--no-stop` (keep the session running when the window closes), `--help`.

### 5. Register Google Play (once)

After Android boots for the first time, Google Play may refuse to work because the device is "uncertified". Get the device ID:

```bash
sudo waydroid shell -- sh -c 'ANDROID_RUNTIME_ROOT=/apex/com.android.runtime ANDROID_DATA=/data ANDROID_TZDATA_ROOT=/apex/com.android.tzdata ANDROID_I18N_ROOT=/apex/com.android.i18n sqlite3 /data/data/com.google.android.gsf/databases/gservices.db "select * from main where name = \"android_id\";"'
```

Copy the number after `android_id|`, enter it at https://www.google.com/android/uncertified, wait a few minutes, then restart Waydroid.

### Notes

- If a Waydroid session is already running when the app starts, the app does **not** stop it, so game progress stays safe. Save your game, run `waydroid session stop`, then open the app again.
- The close button asks for confirmation first, then runs `waydroid session stop`.
- Status: stage 1 prototype (window, minimize and close buttons, mouse and keyboard). A side menu (Home, Back, screenshot, volume, install APK) comes later.

## License

GPL-3.0, the same as Waydroid. See [LICENSE](../LICENSE).
