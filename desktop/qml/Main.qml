import QtQuick
import QtWayland.Compositor
import QtWayland.Compositor.XdgShell

// Compositor Wayland kecil: Waydroid menggambar ke sini, dan kita tampilkan
// hasilnya di dalam satu jendela desktop biasa (dengan bar judul GNOME/Qt).
WaylandCompositor {
    id: comp

    // socketName adalah properti bawaan WaylandCompositor, diisi dari main.cpp.
    property int screenWidth: 1280
    property int screenHeight: 720
    property bool closeConfirmed: false
    // Mode uji (--self-test DIR): ubah ukuran jendela sendiri dan simpan foto.
    property string selfTestDir: ""
    property var androidItem: null

    function startClient() { control.start() }
    // Sembunyikan jendela dulu supaya terasa langsung tertutup, lalu matikan
    // Android di belakang dan keluar.
    function closeNow() {
        win.visible = false
        control.shutdown()
    }
    onCreatedChanged: if (created) Qt.callLater(startClient)
    Component.onCompleted: if (created) Qt.callLater(startClient)

    ListModel { id: surfaces }

    WaylandOutput {
        id: output
        sizeFollowsWindow: true

        window: Window {
            id: win
            width: comp.screenWidth
            height: comp.screenHeight
            minimumWidth: 320
            minimumHeight: 180
            visible: true
            title: "Waydroid Desktop"
            color: "black"

            onClosing: (close) => {
                close.accepted = false
                if (control.busy)
                    return
                if (!comp.closeConfirmed && surfaces.count > 0 && !control.testMode) {
                    confirm.visible = true
                    return
                }
                comp.closeNow()
            }

            // Layar Android. Kalau jendela diubah ukurannya, gambar diskalakan
            // supaya pas; koordinat mouse ikut diskalakan oleh Qt Quick.
            Item {
                id: screen
                anchors.fill: parent

                Repeater {
                    model: surfaces
                    ShellSurfaceItem {
                        shellSurface: model.shellSurface
                        transformOrigin: Item.TopLeft
                        property real fit: (width > 0 && height > 0)
                                           ? Math.min(screen.width / width, screen.height / height) : 1
                        scale: fit
                        x: Math.round((screen.width - width * fit) / 2)
                        y: Math.round((screen.height - height * fit) / 2)
                        onSurfaceDestroyed: surfaces.remove(index)
                        Component.onCompleted: { takeFocus(); comp.androidItem = this }
                        onWidthChanged: console.log("[android] ukuran layar Android:", width, "x", height)
                    }
                }
            }

            // Pesan status (menyalakan, error, mematikan).
            Rectangle {
                anchors.centerIn: parent
                visible: statusText.text.length > 0 && (surfaces.count === 0 || control.busy)
                width: statusText.implicitWidth + 48
                height: statusText.implicitHeight + 32
                radius: 12
                color: "#202124"
                Text {
                    id: statusText
                    anchors.centerIn: parent
                    text: control.status
                    color: "white"
                    font.pixelSize: 16
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            // Konfirmasi sebelum menutup: progres game bisa hilang.
            Rectangle {
                id: confirm
                visible: false
                anchors.fill: parent
                color: "#b0000000"

                MouseArea { anchors.fill: parent }   // tahan klik ke Android

                Rectangle {
                    anchors.centerIn: parent
                    width: 420
                    height: col.implicitHeight + 40
                    radius: 12
                    color: "#2b2c2f"

                    Column {
                        id: col
                        anchors.centerIn: parent
                        spacing: 16
                        width: parent.width - 40

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            color: "white"
                            font.pixelSize: 16
                            text: "Tutup Android?\n\nSimpan progres game dulu. Menutup jendela akan mematikan sesi Waydroid."
                        }
                        Row {
                            spacing: 12
                            anchors.right: parent.right
                            DialogButton {
                                label: "Batal"
                                onClicked: confirm.visible = false
                            }
                            DialogButton {
                                label: "Tutup"
                                accent: true
                                onClicked: {
                                    confirm.visible = false
                                    comp.closeConfirmed = true
                                    comp.closeNow()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component DialogButton: Rectangle {
        property string label
        property bool accent: false
        signal clicked()
        width: Math.max(96, t.implicitWidth + 32)
        height: 36
        radius: 8
        color: accent ? (ma.containsMouse ? "#e0554b" : "#d93025")
                      : (ma.containsMouse ? "#4a4b4f" : "#3c3d41")
        Text { id: t; anchors.centerIn: parent; text: parent.label; color: "white"; font.pixelSize: 14 }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: parent.clicked() }
    }

    XdgShell {
        onToplevelCreated: (toplevel, xdgSurface) => {
            // Kunci ukuran "layar" yang dilaporkan ke Android. Kalau ikut
            // berubah saat jendela di-resize, Waydroid ikut menskalakan
            // gambarnya sendiri dan hasilnya terskala dua kali (terpotong).
            output.sizeFollowsWindow = false
            surfaces.append({ shellSurface: xdgSurface })
            // Waydroid memakai ukuran ini untuk layar Android.
            toplevel.sendMaximized(Qt.size(win.width, win.height))
        }
    }

    // Beri tahu aplikasi di dalam bahwa bingkai jendela diurus oleh kita.
    XdgDecorationManagerV1 {
        preferredMode: XdgToplevel.ServerSideDecoration
    }

    // wp_viewporter ditambahkan dari main.cpp (Qt 6.4 belum punya tipe QML-nya).

    // ---- Mode uji otomatis ----
    property int selfTestStep: -1
    readonly property var selfTestSteps: [
        { name: "01-normal",         act: function() {} },
        { name: "02-resize-1600x900", act: function() { win.width = 1600; win.height = 900 } },
        { name: "03-resize-900x700",  act: function() { win.width = 900; win.height = 700 } },
        { name: "04-maximized",      act: function() { win.showMaximized() } },
        // Wayland tidak mengizinkan aplikasi memunculkan dirinya sendiri dari
        // minimize (pengguna harus klik ikon di dock), jadi uji berhenti di sini.
        // Saat diminimize, jendela tidak digambar, jadi tidak bisa dipotret.
        { name: "05-minimized",      act: function() { win.showMinimized() }, noGrab: true }
    ]
    function selfTestLog(name) {
        var a = androidItem
        console.log("[selftest]", name, "jendela", win.width + "x" + win.height,
                    "visibility", win.visibility,
                    "android", a ? (a.width + "x" + a.height + " skala " + a.scale.toFixed(3)
                                    + " posisi " + a.x + "," + a.y) : "-")
    }
    onAndroidItemChanged: if (androidItem && selfTestDir.length > 0 && selfTestStep < 0) selfTestStart.start()
    property Timer selfTestStart: Timer { interval: 25000; onTriggered: comp.selfTestNext() }
    property Timer selfTestWait: Timer {
        interval: 4000
        onTriggered: {
            var step = comp.selfTestSteps[comp.selfTestStep]
            comp.selfTestLog(step.name)
            if (step.noGrab) { comp.selfTestNext(); return }
            var path = comp.selfTestDir + "/" + step.name + ".png"
            var ok = screen.grabToImage(function(r) {
                console.log("[selftest] simpan", path, r.saveToFile(path))
                comp.selfTestNext()
            })
            if (!ok) { console.log("[selftest] gagal memotret", step.name); comp.selfTestNext() }
        }
    }
    function selfTestNext() {
        selfTestStep++
        if (selfTestStep >= selfTestSteps.length) {
            console.log("[selftest] selesai")
            closeNow()
            return
        }
        selfTestSteps[selfTestStep].act()
        selfTestWait.start()
    }
}
