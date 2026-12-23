#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>
#include <QtWaylandCompositor/QWaylandCompositor>
#include <QtWaylandCompositor/QWaylandViewporter>

#include <QSocketNotifier>
#include <csignal>
#include <sys/socket.h>
#include <unistd.h>

#include <QProcess>
#include <fcntl.h>
#include <sys/file.h>

#include "shortcuts.h"
#include "waydroidcontrol.h"

// SIGTERM/SIGINT (logout, Ctrl+C) dialihkan ke jalur tutup yang sama dengan
// tombol X, supaya sesi Waydroid dimatikan dengan rapi.
static int s_signalFd[2] = {-1, -1};
static void onSignal(int)
{
    char c = 1;
    (void)!::write(s_signalFd[0], &c, 1);
}

// Apakah socket Wayland ini sedang dipakai Waydroid Desktop lain?
// (libwayland mengunci <socket>.lock dengan flock selama compositor hidup.)
static bool socketInUse(const QString &socketName)
{
    const QByteArray lock = qgetenv("XDG_RUNTIME_DIR") + '/' + socketName.toUtf8() + ".lock";
    const int fd = ::open(lock.constData(), O_RDONLY | O_CLOEXEC);
    if (fd < 0)
        return false;
    const bool busy = ::flock(fd, LOCK_EX | LOCK_NB) != 0;
    ::close(fd);   // melepas kunci kita (kalau tadi berhasil dikunci)
    return busy;
}

int main(int argc, char *argv[])
{
    // Terima buffer dari GPU (dmabuf, dipakai Waydroid/Mesa) dan wayland-egl.
    // Pakai nama QT_WAYLAND_HARDWARE_INTEGRATION: hanya dibaca bagian
    // compositor. QT_WAYLAND_CLIENT_BUFFER_INTEGRATION juga dibaca oleh jendela
    // kita sendiri (sebagai klien GNOME) dan membuat OpenGL-nya gagal.
    if (qEnvironmentVariableIsEmpty("QT_WAYLAND_HARDWARE_INTEGRATION"))
        qputenv("QT_WAYLAND_HARDWARE_INTEGRATION", "linux-dmabuf-unstable-v1;wayland-egl");
    // Mesa 25 tidak lagi punya eglBindWaylandDisplayWL. Tanpa saklar ini Qt 6.4
    // berhenti menyiapkan dmabuf sebelum mengecek dukungan "modifier", lalu
    // menolak buffer GPU Intel (tiled) dari Waydroid dan crash.
    if (qEnvironmentVariableIsEmpty("QT_WAYLAND_IGNORE_BIND_DISPLAY"))
        qputenv("QT_WAYLAND_IGNORE_BIND_DISPLAY", "1");

    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationName("waydroid-desktop");
    QGuiApplication::setApplicationDisplayName("Waydroid Desktop");
    QGuiApplication::setDesktopFileName("waydroid-desktop");
    // Penutupan jendela diatur sendiri (tanya dulu, matikan sesi, baru keluar).
    QGuiApplication::setQuitOnLastWindowClosed(false);

    QCommandLineParser parser;
    parser.setApplicationDescription("Jendela desktop untuk Waydroid");
    parser.addHelpOption();
    QCommandLineOption widthOpt("width", "Lebar layar Android.", "px", "1280");
    QCommandLineOption heightOpt("height", "Tinggi layar Android.", "px", "720");
    QCommandLineOption socketOpt("socket", "Nama socket Wayland.", "nama", "waydroid-desktop-0");
    QCommandLineOption testOpt("test-client",
        "Mode uji: jalankan program ini (mis. gnome-calculator) di dalam jendela, bukan Waydroid.",
        "perintah");
    QCommandLineOption selfTestOpt("self-test",
        "Uji otomatis: ubah ukuran, maximize, minimize, simpan foto ke folder ini, lalu tutup.",
        "folder");
    QCommandLineOption resetSizeOpt("reset-size",
        "Ukur ulang ukuran layar Android (misalnya setelah ganti monitor).");
    QCommandLineOption appOpt("app",
        "Buka aplikasi Android ini (nama paket, mis. com.neopawstudio.warunglife) di dalam jendela.",
        "paket");
    QCommandLineOption restoreOpt("restore-shortcuts",
        "Kembalikan semua ikon Waydroid di Show Apps seperti semula, lalu keluar.");
    QCommandLineOption noStopOpt("no-stop", "Jangan jalankan 'waydroid session stop' saat ditutup.");
    parser.addOptions({widthOpt, heightOpt, socketOpt, testOpt, selfTestOpt, resetSizeOpt, appOpt, restoreOpt, noStopOpt});
    parser.process(app);

    if (parser.isSet(restoreOpt)) {
        Shortcuts::restore();
        return 0;
    }

    const QString socketName = parser.value(socketOpt);

    // Sudah ada jendela Waydroid Desktop: jangan buka jendela kedua (socket-nya
    // sama). Kalau diminta membuka aplikasi, buka di Android yang sudah jalan.
    if (socketInUse(socketName)) {
        if (parser.isSet(appOpt)) {
            QProcess p;
            QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
            env.insert("WAYLAND_DISPLAY", socketName);
            p.setProcessEnvironment(env);
            p.setProcessChannelMode(QProcess::ForwardedChannels);
            p.start("waydroid", {"app", "launch", parser.value(appOpt)});
            p.waitForFinished(30000);
        } else {
            qInfo("Waydroid Desktop sudah terbuka. Klik ikonnya di dock untuk menampilkannya.");
        }
        return 0;
    }

    WaydroidControl control(socketName, parser.value(testOpt), !parser.isSet(noStopOpt));
    control.setPendingApp(parser.value(appOpt));
    control.syncShortcuts();

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("control", &control);
    engine.setInitialProperties({
        {"socketName", socketName},
        {"screenWidth", parser.value(widthOpt).toInt()},
        {"screenHeight", parser.value(heightOpt).toInt()},
        // Ukuran Android: dari --width/--height, atau yang tersimpan, atau
        // diukur dari jendela yang di-maximize (0 = ukur).
        {"androidWidth", parser.isSet(widthOpt) || parser.isSet(heightOpt) ? parser.value(widthOpt).toInt()
                         : parser.isSet(resetSizeOpt) ? 0 : control.savedAndroidSize().width()},
        {"androidHeight", parser.isSet(widthOpt) || parser.isSet(heightOpt) ? parser.value(heightOpt).toInt()
                         : parser.isSet(resetSizeOpt) ? 0 : control.savedAndroidSize().height()},
        {"selfTestDir", parser.value(selfTestOpt)},
    });
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;

    // wp_viewporter: opsional bagi Waydroid, membuatnya bisa memakai lapisan
    // latar terpisah. Ditambahkan sebelum event loop, jadi sebelum Waydroid
    // tersambung.
    if (auto *compositor = qobject_cast<QWaylandCompositor *>(engine.rootObjects().first())) {
        auto *viewporter = new QWaylandViewporter(compositor);
        viewporter->initialize();
    }

    if (::socketpair(AF_UNIX, SOCK_STREAM, 0, s_signalFd) == 0) {
        auto *notifier = new QSocketNotifier(s_signalFd[1], QSocketNotifier::Read, &app);
        QObject::connect(notifier, &QSocketNotifier::activated, &app, [&control] {
            char c;
            (void)!::read(s_signalFd[1], &c, 1);
            control.shutdown();
        });
        std::signal(SIGTERM, onSignal);
        std::signal(SIGINT, onSignal);
    }

    return app.exec();
}
