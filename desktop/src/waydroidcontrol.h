#pragma once

#include <QObject>
#include <QProcess>
#include <QHash>
#include <QPointer>
#include <QTimer>
#include <QSet>
#include <QSize>
#include <QString>

// Menjalankan Waydroid (atau program uji lain) yang terhubung ke socket
// Wayland milik aplikasi ini, dan menghentikan sesi saat jendela ditutup.
class WaydroidControl : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool testMode READ testMode CONSTANT)
    // Volume media di dalam Android, 0-100%.
    Q_PROPERTY(int volume READ volume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted NOTIFY volumeChanged)
    // Apakah Android sedang mengeluarkan suara (aliran suaranya ada).
    Q_PROPERTY(bool soundActive READ soundActive NOTIFY volumeChanged)
    // Android sedang "tidur" (container dibekukan lewat tombol Kunci layar).
    Q_PROPERTY(bool frozen READ frozen NOTIFY frozenChanged)

public:
    WaydroidControl(QString socketName, QString testClient, bool stopOnExit,
                    QObject *parent = nullptr);

    QString status() const { return m_status; }
    bool busy() const { return m_busy; }
    bool testMode() const { return !m_testClient.isEmpty(); }
    int volume() const { return m_steps > 0 ? qRound(100.0 * m_level / m_steps) : 0; }
    bool muted() const { return m_muted; }
    bool soundActive() const { return !m_streams.isEmpty(); }
    bool frozen() const { return m_frozen; }

    // Kunci layar: bekukan / cairkan container Android lewat D-Bus Waydroid
    // (tanpa root). Android dan game berhenti sementara, seperti HP tidur.
    Q_INVOKABLE void freeze();
    Q_INVOKABLE void unfreeze();

    // Atur volume tanpa root: lewat pactl ke aliran suara Waydroid.
    Q_INVOKABLE void changeVolume(int deltaPercent);
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void refreshVolume();
    Q_INVOKABLE void sendAndroidKey(QObject *seat, int evdevCode);
    // Keyboard Wayland tempat tombol volume dikirim ke Android.
    Q_INVOKABLE void setSeat(QObject *seat);

    // Ukuran layar Android = ukuran "monitor" (wl_output) yang dilaporkan ke
    // Waydroid. Waydroid hanya membacanya sekali saat Android menyala.
    Q_INVOKABLE void setOutputMode(QObject *output, int width, int height);
    Q_INVOKABLE QSize savedAndroidSize() const;
    // Matikan lalu nyalakan lagi Android tanpa menutup jendela.
    Q_INVOKABLE void restart();

    // Aplikasi Android yang dibuka setelah Android siap (--app <paket>).
    void setPendingApp(const QString &package) { m_pendingApp = package; }
    // Dipanggil QML saat layar Android pertama kali muncul.
    Q_INVOKABLE void androidShown();
    // Perbarui ikon di Show Apps (lihat shortcuts.h).
    Q_INVOKABLE void syncShortcuts();
    Q_INVOKABLE void saveAndroidSize(int width, int height);

    // Dipanggil dari QML setelah socket Wayland siap.
    Q_INVOKABLE void start();
    // Hentikan sesi Waydroid (kalau perlu), lalu keluar dari aplikasi.
    Q_INVOKABLE void shutdown();

signals:
    void statusChanged();
    void busyChanged();
    void volumeChanged();
    void frozenChanged();

private:
    void setStatus(const QString &s);
    void setBusy(bool b);
    QProcessEnvironment clientEnvironment() const;
    bool waydroidSessionRunning(QString *output) const;
    void launchClient(const QString &program, const QStringList &args);
    QList<int> waydroidStreams();

    QString m_socketName;
    QString m_testClient;
    bool m_stopOnExit;
    QString m_status;
    bool m_busy = false;
    int m_steps = 15;      // langkah volume media Android
    int m_level = 15;      // langkah sekarang
    bool m_muted = false;
    QSet<int> m_streams;   // aliran suara Waydroid yang sudah diatur
    QPointer<QObject> m_seat;
    QList<int> m_keyQueue;
    QTimer *m_keyTimer = nullptr;
    void saveVolume() const;
    void applyStream(int id);
    void queueKeys(int evdevCode, int count);
    void syncAndroidVolume();
    bool m_shuttingDown = false;
    bool m_restarting = false;
    bool m_frozen = false;
    QString m_pendingApp;
    void launchApp(const QString &package, int attempt);
    void onAndroidReady();
    bool containerCall(const QString &method);
    QProcess *m_client = nullptr;
};
