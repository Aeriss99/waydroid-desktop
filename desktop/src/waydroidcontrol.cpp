#include "waydroidcontrol.h"
#include "shortcuts.h"

#include <QCoreApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QFileInfo>
#include <QSettings>
#include <QtWaylandCompositor/QWaylandOutput>
#include <QtWaylandCompositor/QWaylandSeat>
#include <QtWaylandCompositor/QWaylandOutputMode>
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
    QSettings settings("waydroid-desktop", "waydroid-desktop");
    m_steps = qBound(5, settings.value("sound/androidSteps", 15).toInt(), 100);
    m_level = qBound(0, settings.value("sound/androidLevel", m_steps).toInt(), m_steps);
    m_muted = settings.value("sound/muted", false).toBool();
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
    // Baca keluaran Waydroid sendiri (tetap diteruskan ke terminal), supaya
    // tahu kapan Android benar-benar siap.
    m_client->setProcessChannelMode(QProcess::MergedChannels);
    connect(m_client, &QProcess::readyReadStandardOutput, this, [this] {
        QProcess *c = m_client;
        if (!c)
            return;
        while (c->canReadLine()) {
            const QString line = QString::fromUtf8(c->readLine()).trimmed();
            qInfo().noquote() << line;
            if (line.contains("is ready"))
                onAndroidReady();
        }
    });

    connect(m_client, &QProcess::errorOccurred, this, [this, program](QProcess::ProcessError) {
        setStatus(QStringLiteral("Gagal menjalankan %1: %2").arg(program, m_client->errorString()));
    });
    connect(m_client, &QProcess::finished, this, [this](int code, QProcess::ExitStatus) {
        if (m_shuttingDown || m_restarting)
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
    unfreeze();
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

// Kirim tombol fisik (kode evdev, mis. 115 = volume naik) ke Android lewat
// keyboard Wayland. Android memprosesnya seperti tombol di HP.
void WaydroidControl::sendAndroidKey(QObject *obj, int evdevCode)
{
    auto *seat = qobject_cast<QWaylandSeat *>(obj);
    if (!seat)
        return;
    // Keyboard Wayland memakai kode xkb = kode evdev + 8.
    seat->sendKeyPressEvent(uint(evdevCode + 8));
    seat->sendKeyReleaseEvent(uint(evdevCode + 8));
    qInfo() << "[tombol] kirim kode" << evdevCode << "ke Android";
}

// ---- Volume ----
//
// Volume diatur di dalam Android, persis seperti tombol volume di HP: + / -
// mengirim tombol volume ke Android. Android tidak bisa ditanya volumenya
// tanpa root, jadi setiap kali Android menyala volumenya disetel ulang ke
// angka yang tersimpan (turunkan sampai habis, lalu naikkan sebanyak itu).
// Di sisi Ubuntu aliran suara Android dibiarkan 100% (tidak dikeraskan,
// supaya tidak pecah); Mute memakai saklar mute aliran itu.

static constexpr int KeyVolumeDown = 114;
static constexpr int KeyVolumeUp = 115;

void WaydroidControl::setSeat(QObject *seat)
{
    m_seat = seat;
}

void WaydroidControl::queueKeys(int evdevCode, int count)
{
    for (int i = 0; i < count; ++i)
        m_keyQueue << evdevCode;
    if (!m_keyTimer) {
        m_keyTimer = new QTimer(this);
        m_keyTimer->setInterval(35);
        connect(m_keyTimer, &QTimer::timeout, this, [this] {
            if (m_keyQueue.isEmpty()) {
                m_keyTimer->stop();
                return;
            }
            auto *seat = qobject_cast<QWaylandSeat *>(m_seat.data());
            if (!seat || m_frozen)
                return;   // tunggu sampai bisa dikirim
            const uint key = uint(m_keyQueue.takeFirst() + 8);   // xkb = evdev + 8
            seat->sendKeyPressEvent(key);
            seat->sendKeyReleaseEvent(key);
        });
    }
    if (!m_keyTimer->isActive())
        m_keyTimer->start();
}

void WaydroidControl::syncAndroidVolume()
{
    if (testMode())
        return;
    // Jumlah langkah volume media Android (bawaan Android: 15).
    auto *p = new QProcess(this);
    p->setProcessEnvironment(clientEnvironment());
    connect(p, &QProcess::finished, this, [this, p] {
        const int steps = QString::fromUtf8(p->readAllStandardOutput()).trimmed().toInt();
        p->deleteLater();
        if (steps >= 5 && steps <= 100 && steps != m_steps) {
            m_level = qRound(double(m_level) * steps / m_steps);
            m_steps = steps;
        }
        m_level = qBound(0, m_level, m_steps);
        m_keyQueue.clear();
        queueKeys(KeyVolumeDown, m_steps + 3);
        queueKeys(KeyVolumeUp, m_level);
        emit volumeChanged();
        qInfo() << "[volume] Android disetel ke" << m_level << "/" << m_steps;
    });
    p->start("waydroid", {"prop", "get", "ro.config.media_vol_steps"});
}

QList<int> WaydroidControl::waydroidStreams()
{
    QList<int> ids;
    QProcess p;
    p.start("pactl", {"-f", "json", "list", "sink-inputs"});
    if (!p.waitForFinished(3000))
        return ids;
    const QJsonArray list = QJsonDocument::fromJson(p.readAllStandardOutput()).array();
    QSet<int> seen;
    for (const QJsonValue &v : list) {
        const QJsonObject o = v.toObject();
        if (o.value("properties").toObject().value("application.name").toString() != "Waydroid")
            continue;
        const int id = o.value("index").toInt();
        ids << id;
        seen.insert(id);
        if (!m_streams.contains(id))
            applyStream(id);   // aliran baru: 100% dan status mute kita
    }
    const bool changed = (seen.isEmpty() != m_streams.isEmpty());
    m_streams = seen;
    if (changed)
        emit volumeChanged();
    return ids;
}

void WaydroidControl::applyStream(int id)
{
    QProcess::execute("pactl", {"set-sink-input-volume", QString::number(id), "100%"});
    QProcess::execute("pactl", {"set-sink-input-mute", QString::number(id), m_muted ? "1" : "0"});
}

void WaydroidControl::saveVolume() const
{
    QSettings settings("waydroid-desktop", "waydroid-desktop");
    settings.setValue("sound/androidLevel", m_level);
    settings.setValue("sound/androidSteps", m_steps);
    settings.setValue("sound/muted", m_muted);
    settings.remove("sound/volume");   // cara lama (dikeraskan di Ubuntu)
}

void WaydroidControl::refreshVolume()
{
    waydroidStreams();
}

void WaydroidControl::changeVolume(int delta)
{
    if (delta > 0 && m_muted) {
        m_muted = false;
        for (int id : waydroidStreams())
            applyStream(id);
    }
    const int next = qBound(0, m_level + (delta > 0 ? 1 : -1), m_steps);
    if (next != m_level)
        queueKeys(delta > 0 ? KeyVolumeUp : KeyVolumeDown, 1);
    m_level = next;
    saveVolume();
    emit volumeChanged();
    qInfo() << "[volume]" << volume() << "% (" << m_level << "/" << m_steps << ") mute" << m_muted;
}

void WaydroidControl::toggleMute()
{
    m_muted = !m_muted;
    saveVolume();
    for (int id : waydroidStreams())
        applyStream(id);
    emit volumeChanged();
    qInfo() << "[volume]" << volume() << "% mute" << m_muted;
}

// ---- Ukuran layar Android ----

void WaydroidControl::setOutputMode(QObject *obj, int width, int height)
{
    auto *output = qobject_cast<QWaylandOutput *>(obj);
    if (!output || width < 100 || height < 100)
        return;
    output->setSizeFollowsWindow(false);
    const QWaylandOutputMode mode(QSize(width, height), 60000);
    output->addMode(mode, true);
    output->setCurrentMode(mode);
    qInfo().noquote() << "[android] ukuran layar Android diatur ke" << width << "x" << height;
}

QSize WaydroidControl::savedAndroidSize() const
{
    QSettings settings("waydroid-desktop", "waydroid-desktop");
    return settings.value("android/fullSize").toSize();
}

void WaydroidControl::saveAndroidSize(int width, int height)
{
    QSettings settings("waydroid-desktop", "waydroid-desktop");
    settings.setValue("android/fullSize", QSize(width, height));
}

// ---- Restart ----

void WaydroidControl::restart()
{
    if (m_busy || m_shuttingDown || testMode())
        return;
    unfreeze();
    m_restarting = true;
    setBusy(true);
    setStatus(QStringLiteral("Menyalakan ulang Android ..."));

    auto again = [this]() {
        if (!m_restarting)
            return;
        if (m_client) {
            if (m_client->state() != QProcess::NotRunning) {
                m_client->terminate();
                if (!m_client->waitForFinished(3000))
                    m_client->kill();
            }
            m_client->deleteLater();
            m_client = nullptr;
        }
        m_restarting = false;
        setBusy(false);
        start();
    };
    auto *stop = new QProcess(this);
    stop->setProcessChannelMode(QProcess::ForwardedChannels);
    connect(stop, &QProcess::finished, this, again);
    connect(stop, &QProcess::errorOccurred, this, again);
    QTimer::singleShot(20000, this, again);
    stop->start("waydroid", {"session", "stop"});
}

// ---- Kunci layar (bekukan Android) ----

bool WaydroidControl::containerCall(const QString &method)
{
    QProcess p;
    p.start("gdbus", {"call", "--system", "--dest", "id.waydro.Container",
                      "--object-path", "/ContainerManager",
                      "--method", "id.waydro.ContainerManager." + method});
    const bool ok = p.waitForFinished(10000) && p.exitStatus() == QProcess::NormalExit
                    && p.exitCode() == 0;
    if (!ok)
        qWarning().noquote() << "[kunci]" << method << "gagal:" << p.readAllStandardError().trimmed();
    return ok;
}

void WaydroidControl::freeze()
{
    if (m_frozen || m_busy || testMode())
        return;
    if (containerCall("Freeze")) {
        m_frozen = true;
        emit frozenChanged();
        qInfo() << "[kunci] Android ditidurkan";
    }
}

void WaydroidControl::unfreeze()
{
    if (!m_frozen)
        return;
    containerCall("Unfreeze");
    m_frozen = false;
    emit frozenChanged();
    qInfo() << "[kunci] Android dibangunkan";
}

// ---- Membuka aplikasi Android & ikon ----

void WaydroidControl::androidShown()
{
}

void WaydroidControl::onAndroidReady()
{
    if (testMode())
        return;
    QTimer::singleShot(1500, this, &WaydroidControl::syncAndroidVolume);
    // Waydroid masih merapikan layar utama sesaat setelah "ready".
    if (!m_pendingApp.isEmpty()) {
        const QString pkg = m_pendingApp;
        m_pendingApp.clear();
        QTimer::singleShot(4000, this, [this, pkg] { launchApp(pkg, 1); });
    }
    QTimer::singleShot(5000, this, &WaydroidControl::syncShortcuts);
}

void WaydroidControl::launchApp(const QString &package, int attempt)
{
    auto *p = new QProcess(this);
    p->setProcessEnvironment(clientEnvironment());
    p->setProcessChannelMode(QProcess::ForwardedChannels);
    connect(p, &QProcess::finished, this, [this, p, package, attempt](int code) {
        p->deleteLater();
        if (code != 0 && attempt < 3)
            QTimer::singleShot(4000, this, [this, package, attempt] { launchApp(package, attempt + 1); });
    });
    qInfo().noquote() << "[app] buka" << package;
    p->start("waydroid", {"app", "launch", package});
}

void WaydroidControl::syncShortcuts()
{
    if (testMode())
        return;
    // Pakai path terpasang (~/.local/bin) supaya ikon tetap benar walaupun
    // aplikasi sedang dijalankan dari folder build.
    QString exe = QStringLiteral(WAYDROID_DESKTOP_EXEC);
    if (!QFileInfo(exe).isExecutable())
        exe = QCoreApplication::applicationFilePath();
    Shortcuts::sync(exe);
}
