#pragma once

#include <QObject>
#include <QProcess>
#include <QString>

// Menjalankan Waydroid (atau program uji lain) yang terhubung ke socket
// Wayland milik aplikasi ini, dan menghentikan sesi saat jendela ditutup.
class WaydroidControl : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool testMode READ testMode CONSTANT)

public:
    WaydroidControl(QString socketName, QString testClient, bool stopOnExit,
                    QObject *parent = nullptr);

    QString status() const { return m_status; }
    bool busy() const { return m_busy; }
    bool testMode() const { return !m_testClient.isEmpty(); }

    // Dipanggil dari QML setelah socket Wayland siap.
    Q_INVOKABLE void start();
    // Hentikan sesi Waydroid (kalau perlu), lalu keluar dari aplikasi.
    Q_INVOKABLE void shutdown();

signals:
    void statusChanged();
    void busyChanged();

private:
    void setStatus(const QString &s);
    void setBusy(bool b);
    QProcessEnvironment clientEnvironment() const;
    bool waydroidSessionRunning(QString *output) const;
    void launchClient(const QString &program, const QStringList &args);

    QString m_socketName;
    QString m_testClient;
    bool m_stopOnExit;
    QString m_status;
    bool m_busy = false;
    bool m_shuttingDown = false;
    QProcess *m_client = nullptr;
};
