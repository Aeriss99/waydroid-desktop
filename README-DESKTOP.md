# Waydroid Desktop

[Bahasa Indonesia](#bahasa-indonesia) · [English](#english)

---

## Bahasa Indonesia

Menampilkan Waydroid di dalam **jendela desktop biasa** di Ubuntu: ada bar judul dengan tombol minimize dan X, jendela bisa digeser, dan tidak memenuhi layar.

**Khusus Ubuntu/Linux** dengan sesi Wayland (sudah dicoba di Ubuntu 24.04, GNOME 46). Tidak untuk Windows atau macOS, karena Waydroid hanya bisa berjalan di Linux.

> **Resmi dan buatan sendiri dipisah.**
> - **Waydroid** adalah proyek resmi: [waydroid/waydroid](https://github.com/waydroid/waydroid) (GPL-3.0). Branch `main` di repo ini adalah salinan Waydroid resmi tanpa perubahan.
> - **Waydroid Desktop** (folder `desktop/` di branch `desktop-app`) adalah buatan fork ini, juga GPL-3.0. Ini bukan proyek resmi Waydroid.

### Cara kerja

Aplikasi ini adalah compositor Wayland kecil (Qt Wayland Compositor). Aplikasi membuat socket Wayland sendiri bernama `waydroid-desktop-0`, lalu menjalankan `waydroid show-full-ui` dengan `WAYLAND_DISPLAY=waydroid-desktop-0`. Android menggambar ke socket itu, dan hasilnya tampil di dalam satu jendela.

### 1. Syarat: Waydroid sudah terpasang

Pasang Waydroid mengikuti [panduan resmi Waydroid](https://docs.waydro.id/usage/install-on-desktops). Untuk Google Play, ikuti juga [panduan sertifikasi Google Play resmi](https://docs.waydro.id/faq/google-play-certification).

### 2. Pasang paket untuk build

```bash
sudo apt install git cmake build-essential qt6-base-dev qt6-declarative-dev qt6-wayland-dev qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtwayland-compositor qml6-module-qtqml qml6-module-qtqml-models qml6-module-qtqml-workerscript
```

### 3. Clone dan build Waydroid Desktop

```bash
git clone -b desktop-app https://github.com/Aeriss99/waydroid-desktop.git ~/Development/waydroid-desktop
```

```bash
cmake -S ~/Development/waydroid-desktop/desktop -B ~/Development/waydroid-desktop/desktop/build
```

```bash
cmake --build ~/Development/waydroid-desktop/desktop/build -j4
```

### 4. Pasang ke menu aplikasi (tanpa sudo)

Memasang aplikasi ke `~/.local/bin` dan menambah ikon **Waydroid Desktop** di Show Apps Ubuntu:

```bash
cmake -S ~/Development/waydroid-desktop/desktop -B ~/Development/waydroid-desktop/desktop/build -DCMAKE_INSTALL_PREFIX=$HOME/.local
```

```bash
cmake --build ~/Development/waydroid-desktop/desktop/build -j4 && cmake --install ~/Development/waydroid-desktop/desktop/build
```

Setelah itu buka **Show Apps**, cari **Waydroid Desktop**, lalu klik.

### 5. Jalankan dari terminal (opsional)

```bash
~/.local/bin/waydroid-desktop
```

Uji tanpa Waydroid (Kalkulator GNOME tampil di dalam jendela):

```bash
~/.local/bin/waydroid-desktop --test-client gnome-calculator
```

Pilihan lain: `--width 1600 --height 900` (atur resolusi Android sendiri), `--reset-size` (ukur ulang, misalnya setelah ganti monitor), `--no-stop` (tidak mematikan sesi saat jendela ditutup), `--self-test FOLDER` (uji otomatis resize, maximize, minimize dan simpan foto), `--help`.

**Layar penuh.** Saat pertama kali dibuka, jendela di-maximize sebentar untuk mengukur luas layar, lalu Android dinyalakan dengan resolusi persis seukuran itu (disimpan di `~/.config/waydroid-desktop/`). Jadi saat di-maximize, Android penuh tanpa garis hitam. Waydroid hanya membaca ukuran layar saat Android menyala, jadi setelah Anda selesai menarik tepi jendela, ukurannya otomatis dirapikan ke perbandingan sisi yang sama dengan Android (seperti pemutar video), supaya tidak ada area hitam.

**Menu samping melayang** (kanan): tersembunyi otomatis supaya layar Android tetap penuh. Arahkan mouse ke tepi kanan jendela (atau klik garis tipis di tepi kanan) untuk memunculkannya; menu hilang sendiri setelah mouse keluar, atau klik **» Sembunyi**.
- **⏻ Power**: *Kunci layar* (Android ditidurkan/dibekukan, klik untuk membangunkan), *Restart Android*, *Matikan Android*.
- **＋ Vol** / **－ Vol** dan **Mute**: mengatur volume media **di dalam Android**, persis seperti tombol volume di HP (satu klik = satu langkah, biasanya 15 langkah). Saat ditekan, bar volume dan persentasenya muncul sebentar di atas layar. Volume diingat dan disetel ulang setiap kali Android menyala. Mute mematikan suara Android lewat `pactl`, tanpa sudo.

**Ikon di Show Apps.** Aplikasi ini merapikan ikon otomatis (tanpa sudo, file Waydroid di `/usr/share` tidak diubah):
- Ikon **Waydroid** resmi disembunyikan, karena membuka Android di luar jendela ini.
- Ikon aplikasi Android yang dibuat Waydroid (misalnya game) diganti dengan ikon yang membuka aplikasi itu **di dalam** Waydroid Desktop (`waydroid-desktop --app <paket>`). Kalau Waydroid Desktop sudah terbuka, aplikasinya dibuka di jendela yang sama.

Untuk mengembalikan semua ikon seperti semula:

```bash
~/.local/bin/waydroid-desktop --restore-shortcuts
```

### Catatan

- Kalau sesi Waydroid sudah berjalan sebelum aplikasi ini dibuka, aplikasi **tidak** menghentikannya, supaya progres game aman. Simpan progres game, jalankan `waydroid session stop`, lalu buka aplikasi ini lagi.
- Tombol X meminta konfirmasi dulu, lalu menjalankan `waydroid session stop`.
- Buka satu jendela saja. Jendela kedua dengan nama socket yang sama akan langsung tertutup.
- Status: prototipe tahap 1 (jendela, tombol minimize dan X, mouse dan keyboard). Menu samping: power, volume, dan mute sudah ada; Home, Back, screenshot, dan install APK menyusul.

---

## English

Runs Waydroid inside a **regular desktop window** on Ubuntu, with a title bar, minimize and close buttons, and a movable window that does not fill the screen.

**Ubuntu/Linux only**, on a Wayland session (tested on Ubuntu 24.04, GNOME 46). Not for Windows or macOS, because Waydroid only runs on Linux.

> **Official and fork work are kept apart.**
> - **Waydroid** is the official project: [waydroid/waydroid](https://github.com/waydroid/waydroid) (GPL-3.0). The `main` branch of this repository is an unmodified copy of official Waydroid.
> - **Waydroid Desktop** (the `desktop/` folder on the `desktop-app` branch) is made by this fork, also GPL-3.0. It is not an official Waydroid project.

### How it works

The app is a small Wayland compositor built with Qt Wayland Compositor. It creates its own Wayland socket, `waydroid-desktop-0`, and starts `waydroid show-full-ui` with `WAYLAND_DISPLAY=waydroid-desktop-0`. Android draws to that socket, and the app shows the result inside one window.

### 1. Requirement: Waydroid installed

Install Waydroid with the [official Waydroid guide](https://docs.waydro.id/usage/install-on-desktops). For Google Play, also follow the [official Google Play certification guide](https://docs.waydro.id/faq/google-play-certification).

### 2. Install build dependencies

```bash
sudo apt install git cmake build-essential qt6-base-dev qt6-declarative-dev qt6-wayland-dev qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtwayland-compositor qml6-module-qtqml qml6-module-qtqml-models qml6-module-qtqml-workerscript
```

### 3. Clone and build Waydroid Desktop

```bash
git clone -b desktop-app https://github.com/Aeriss99/waydroid-desktop.git ~/Development/waydroid-desktop
```

```bash
cmake -S ~/Development/waydroid-desktop/desktop -B ~/Development/waydroid-desktop/desktop/build
```

```bash
cmake --build ~/Development/waydroid-desktop/desktop/build -j4
```

### 4. Add to the app menu (no sudo)

Installs the app to `~/.local/bin` and adds a **Waydroid Desktop** icon to Ubuntu's Show Apps:

```bash
cmake -S ~/Development/waydroid-desktop/desktop -B ~/Development/waydroid-desktop/desktop/build -DCMAKE_INSTALL_PREFIX=$HOME/.local
```

```bash
cmake --build ~/Development/waydroid-desktop/desktop/build -j4 && cmake --install ~/Development/waydroid-desktop/desktop/build
```

Then open **Show Apps**, search for **Waydroid Desktop**, and click it.

### 5. Run from a terminal (optional)

```bash
~/.local/bin/waydroid-desktop
```

Test without Waydroid (GNOME Calculator appears inside the window):

```bash
~/.local/bin/waydroid-desktop --test-client gnome-calculator
```

Other options: `--width 1600 --height 900` (set the Android resolution yourself), `--reset-size` (measure again, e.g. after changing monitors), `--no-stop` (keep the session running when the window closes), `--self-test FOLDER` (automatic resize, maximize and minimize test that saves screenshots), `--help`.

**Full screen.** On first launch the window maximizes briefly to measure the screen, then Android starts at exactly that resolution (saved in `~/.config/waydroid-desktop/`). Maximized, Android fills the window with no black bars. Waydroid reads the screen size only when Android boots, so after you finish dragging a window edge, the window snaps to Android's aspect ratio (like a video player) so no black area remains.

**Floating side menu** (right): hidden automatically so the Android screen stays full. Move the mouse to the right edge of the window (or click the thin line there) to show it; it hides again when the mouse leaves, or click **» Sembunyi**.
- **⏻ Power**: *Kunci layar* (lock: Android is put to sleep/frozen, click to wake), *Restart Android*, *Matikan Android* (shut down).
- **＋ Vol** / **－ Vol** and **Mute**: control the media volume **inside Android**, just like a phone's volume buttons (one click = one step, usually 15 steps). Pressing them briefly shows a volume bar with the percentage at the top of the screen. The volume is remembered and set again every time Android boots. Mute silences Android's sound through `pactl`, without sudo.

**Show Apps icons.** The app tidies icons automatically (no sudo, Waydroid's files in `/usr/share` are untouched):
- The official **Waydroid** icon is hidden, because it opens Android outside this window.
- Android app icons created by Waydroid (for example a game) are replaced with icons that open the app **inside** Waydroid Desktop (`waydroid-desktop --app <package>`). If Waydroid Desktop is already open, the app opens in the same window.

To put every icon back the way it was:

```bash
~/.local/bin/waydroid-desktop --restore-shortcuts
```

### Notes

- If a Waydroid session is already running when the app starts, the app does **not** stop it, so game progress stays safe. Save your game, run `waydroid session stop`, then open the app again.
- The close button asks for confirmation first, then runs `waydroid session stop`.
- Open only one window. A second window with the same socket name closes right away.
- Status: stage 1 prototype (window, minimize and close buttons, mouse and keyboard). Side menu: power, volume and mute are done; Home, Back, screenshot and install APK come later.

## Lisensi / License

- Waydroid Desktop (`desktop/`, `README-DESKTOP.md`): GPL-3.0, lihat / see [LICENSE-DESKTOP](LICENSE-DESKTOP).
- Waydroid (semua file lain / all other files): GPL-3.0, lihat / see [LICENSE](LICENSE) dan / and [README.md](README.md).
