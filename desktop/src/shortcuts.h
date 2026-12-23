#pragma once

#include <QString>

// Merapikan shortcut di "Show Apps" Ubuntu, tanpa sudo dan tanpa mengubah
// file milik Waydroid di /usr/share:
//
// - Ikon "Waydroid" resmi disembunyikan lewat file pengganti di
//   ~/.local/share/applications (membuka Android di luar jendela kita).
// - Untuk setiap aplikasi Android yang dibuatkan ikon oleh Waydroid
//   (waydroid.<paket>.desktop), dibuat ikon kembaran yang membuka aplikasi itu
//   di dalam Waydroid Desktop (waydroid-desktop --app <paket>). Ikon asli
//   Waydroid disembunyikan (NoDisplay=true), dan Waydroid tetap
//   mempertahankan NoDisplay saat memperbarui ikonnya.
//
// Semua perubahan diberi tanda X-WaydroidDesktop, jadi bisa dikembalikan
// dengan restoreShortcuts().
namespace Shortcuts {
void sync(const QString &executable);
void restore();
}
