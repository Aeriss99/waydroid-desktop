#include "shortcuts.h"

#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>
#include <QStringList>
#include <QTextStream>

namespace {

const char *kGroup = "[Desktop Entry]";
const char *kHidden = "X-WaydroidDesktop-Hidden";
const char *kTwin = "X-WaydroidDesktop-Twin";
const char *kOfficial = "/usr/share/applications/Waydroid.desktop";

QString appsDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/applications";
}

QStringList readLines(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};
    return QString::fromUtf8(f.readAll()).split('\n');
}

bool writeLines(const QString &path, QStringList lines)
{
    while (!lines.isEmpty() && lines.last().isEmpty())
        lines.removeLast();
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate))
        return false;
    f.write((lines.join('\n') + '\n').toUtf8());
    return true;
}

// Rentang baris grup [Desktop Entry]: [awal isi, akhir) .
bool groupRange(const QStringList &lines, int *begin, int *end)
{
    const int g = lines.indexOf(kGroup);
    if (g < 0)
        return false;
    *begin = g + 1;
    *end = lines.size();
    for (int i = g + 1; i < lines.size(); ++i) {
        if (lines[i].startsWith('[')) {
            *end = i;
            break;
        }
    }
    return true;
}

QString getKey(const QStringList &lines, const QString &key)
{
    int b, e;
    if (!groupRange(lines, &b, &e))
        return {};
    for (int i = b; i < e; ++i)
        if (lines[i].startsWith(key + '='))
            return lines[i].mid(key.size() + 1).trimmed();
    return {};
}

void setKey(QStringList &lines, const QString &key, const QString &value)
{
    int b, e;
    if (!groupRange(lines, &b, &e))
        return;
    for (int i = b; i < e; ++i) {
        if (lines[i].startsWith(key + '=')) {
            lines[i] = key + '=' + value;
            return;
        }
    }
    // Sisipkan sebelum baris kosong terakhir di grup.
    int at = e;
    while (at > b && lines[at - 1].trimmed().isEmpty())
        --at;
    lines.insert(at, key + '=' + value);
}

void removeKey(QStringList &lines, const QString &key)
{
    int b, e;
    if (!groupRange(lines, &b, &e))
        return;
    for (int i = e - 1; i >= b; --i)
        if (lines[i].startsWith(key + '='))
            lines.removeAt(i);
}

QString packageOf(const QString &fileName, const QString &prefix)
{
    return fileName.mid(prefix.size(), fileName.size() - prefix.size() - int(strlen(".desktop")));
}

} // namespace

void Shortcuts::sync(const QString &executable)
{
    const QString dir = appsDir();
    QDir().mkpath(dir);

    // 1. Ikon "Waydroid" resmi: sembunyikan lewat file pengganti milik pengguna.
    const QString officialOverride = dir + "/Waydroid.desktop";
    if (QFile::exists(kOfficial) && !QFile::exists(officialOverride)) {
        QStringList lines = readLines(kOfficial);
        setKey(lines, "NoDisplay", "true");
        setKey(lines, kHidden, "true");
        lines.prepend("# Disembunyikan oleh Waydroid Desktop. Hapus file ini untuk memunculkan lagi.");
        if (writeLines(officialOverride, lines))
            qInfo() << "[shortcut] ikon Waydroid resmi disembunyikan";
    }

    // 2. Ikon aplikasi Android buatan Waydroid -> kembaran yang membuka di jendela kita.
    const QDir d(dir);
    const QStringList originals = d.entryList({"waydroid.*.desktop"}, QDir::Files);
    for (const QString &name : originals) {
        const QString path = dir + '/' + name;
        const QString pkg = packageOf(name, "waydroid.");
        QStringList lines = readLines(path);
        const bool marked = getKey(lines, kHidden) == "true";
        const bool hidden = getKey(lines, "NoDisplay") == "true";
        if (hidden && !marked)
            continue;   // aplikasi sistem yang memang disembunyikan Waydroid

        const QString twinPath = dir + "/waydroid-desktop.app." + pkg + ".desktop";
        const QString appName = getKey(lines, "Name");
        QStringList twin = {
            kGroup,
            "Type=Application",
            "Name=" + appName,
            "Comment=Buka " + appName + " di Waydroid Desktop",
            "Comment[id]=Buka " + appName + " di Waydroid Desktop",
            "Exec=" + executable + " --app " + pkg,
            "Icon=" + getKey(lines, "Icon"),
            "Terminal=false",
            "Categories=X-WayDroid-App;",
            "StartupWMClass=waydroid-desktop",
            QString(kTwin) + '=' + pkg,
        };
        if (readLines(twinPath) != twin + QStringList{QString()}) {
            if (writeLines(twinPath, twin))
                qInfo().noquote() << "[shortcut] ikon" << appName << "-> buka di Waydroid Desktop";
        }
        if (!marked) {
            setKey(lines, "NoDisplay", "true");
            setKey(lines, kHidden, "true");
            writeLines(path, lines);
        }
    }

    // 3. Hapus kembaran untuk aplikasi yang sudah di-uninstall.
    const QStringList twins = d.entryList({"waydroid-desktop.app.*.desktop"}, QDir::Files);
    for (const QString &name : twins) {
        const QString pkg = packageOf(name, "waydroid-desktop.app.");
        if (!QFile::exists(dir + "/waydroid." + pkg + ".desktop")) {
            QFile::remove(dir + '/' + name);
            qInfo().noquote() << "[shortcut] hapus ikon" << pkg << "(aplikasi sudah tidak ada)";
        }
    }
}

void Shortcuts::restore()
{
    const QString dir = appsDir();
    const QDir d(dir);
    for (const QString &name : d.entryList({"waydroid-desktop.app.*.desktop"}, QDir::Files))
        QFile::remove(dir + '/' + name);
    for (const QString &name : d.entryList({"waydroid.*.desktop"}, QDir::Files)) {
        const QString path = dir + '/' + name;
        QStringList lines = readLines(path);
        if (getKey(lines, kHidden) != "true")
            continue;
        removeKey(lines, kHidden);
        removeKey(lines, "NoDisplay");
        writeLines(path, lines);
    }
    const QString officialOverride = dir + "/Waydroid.desktop";
    if (getKey(readLines(officialOverride), kHidden) == "true")
        QFile::remove(officialOverride);
    qInfo() << "[shortcut] semua ikon dikembalikan seperti semula";
}
