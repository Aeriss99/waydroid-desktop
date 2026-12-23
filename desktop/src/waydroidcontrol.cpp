#include "waydroidcontrol.h"

#include <QCoreApplication>
#include <QStandardPaths>
#include <QTimer>
#include <QDebug>

WaydroidControl::WaydroidControl(QString socketName, QString testClient,
                                 bool stopOnExit, QObject *parent)
    : QObject(parent)
    , m_socketName(std::move(socketName))
    , m_testClient(std::move(testClient))
    , m_stopOnExit(stopOnExit)
{
}

void WaydroidControl::setStatus(const QString &s)
{
    if (s == m_status)
        return;
    m_status = s;
    qInfo().noquote() << "[status]" << s;
    emit statusChanged();
}

void WaydroidControl::setBusy(bool b)
{
    if (b == m_busy)
        return;
    m_busy = b;
    emit busyChanged();
}

QProcessEnvironment WaydroidControl::clientEnvironment() const
{
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert("WAYLAND_DISPLAY", m_socketName);
    // Paksa program uji memakai Wayland (socket kita), bukan X11.
    env.remove("DISPLAY");
    env.insert("GDK_BACKEND", "wayland");
    env.insert("QT_QPA_PLATFORM", "wayland");
    env.remove("QT_WAYLAND_HARDWARE_INTEGRATION");
    env.remove("QT_WAYLAND_IGNORE_BIND_DISPLAY");
    return env;
}

bool WaydroidControl::waydroidSessionRunning(QString *output) const
{
    QProcess p;
    p.start("waydroid", {"status"});
    if (!p.waitForFinished(10000))
        return false;
    const QString out = QString::fromUtf8(p.readAllStandardOutput());
    if (output)
        *output = out;
    for (const QString &line : out.split('\n')) {
        if (line.startsWith("Session:") && line.contains("RUNNING"))
            return true;
    }
    return false;
}

void WaydroidControl::launchClient(const QString &program, const QStringList &args)
{
    m_client = new QProcess(this);
    m_client->setProcessEnvironment(clientEnvironment());
    m_client->setProcessChannelMode(QProcess::ForwardedChannels);

    connect(m_client, &QProcess::errorOccurred, this, [this, program](QProcess::ProcessError) {
        setStatus(QStringLiteral("Gagal menjalankan %1: %2").arg(program, m_client->errorString()));
    });
    connect(m_client, &QProcess::finished, this, [this](int code, QProcess::ExitStatus) {
        if (m_shuttingDown)
            return;
        setStatus(QStringLiteral("Program berhenti (kode %1). Lihat pesan di terminal.").arg(code));
    });

    qInfo().noquote() << "[jalan]" << "WAYLAND_DISPLAY=" + m_socketName << program << args.join(' ');
    m_client->start(program, args);
}

void WaydroidControl::start()
{
    if (m_client)
        return;

    if (testMode()) {
        QStringList parts = QProcess::splitCommand(m_testClient);
        if (parts.isEmpty())
            return;
        const QString program = parts.takeFirst();
        setStatus(QStringLiteral("Mode uji: menjalankan %1 ...").arg(program));
        launchClient(program, parts);
        return;
    }

    if (QStandardPaths::findExecutable("waydroid").isEmpty()) {
        setStatus(QStringLiteral("Waydroid belum terpasang. Pasang dulu, lalu buka aplikasi ini lagi."));
        return;
    }

    if (waydroidSessionRunning(nullptr)) {
        // Sesi yang sudah jalan mungkin tersambung ke layar lain (misalnya
        // wayland-0). Jangan dihentikan otomatis: progres game bisa hilang.
        setStatus(QStringLiteral(
            "Sesi Waydroid sudah berjalan di tempat lain.\n"
            "Simpan progres game, jalankan 'waydroid session stop',\n"
            "lalu buka aplikasi ini lagi."));
        m_stopOnExit = false;
        return;
    }

    setStatus(QStringLiteral("Menyalakan Android ... (bisa sampai 1 menit)"));
    // show-full-ui menyalakan sesi sendiri jika belum ada, dan sesi itu
    // memakai WAYLAND_DISPLAY dari environment = socket aplikasi ini.
    launchClient("waydroid", {"show-full-ui"});
}

void WaydroidControl::shutdown()
{
    if (m_shuttingDown)
        return;
    m_shuttingDown = true;
    setBusy(true);

    auto finish = [this]() {
        static bool done = false;   // bisa dipanggil dua kali (selesai + batas waktu)
        if (done)
            return;
        done = true;
        if (m_client && m_client->state() != QProcess::NotRunning) {
            m_client->terminate();
            if (!m_client->waitForFinished(3000))
                m_client->kill();
        }
        // Jangan pakai quit(): di Qt 6, quit() meminta jendela menutup dulu,
        // dan jendela kita menolak (onClosing), jadi aplikasi tidak pernah keluar.
        QCoreApplication::exit(0);
    };

    if (testMode() || !m_stopOnExit || QStandardPaths::findExecutable("waydroid").isEmpty()) {
        finish();
        return;
    }

    setStatus(QStringLiteral("Mematikan Android ..."));
    auto *stop = new QProcess(this);
    stop->setProcessChannelMode(QProcess::ForwardedChannels);
    connect(stop, &QProcess::finished, this, finish);
    connect(stop, &QProcess::errorOccurred, this, finish);
    // Batas waktu supaya jendela tidak menggantung selamanya.
    QTimer::singleShot(20000, this, finish);
    stop->start("waydroid", {"session", "stop"});
}
