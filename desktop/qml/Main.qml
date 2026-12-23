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
    property int sidebarWidth: 60
    property var androidToplevel: null

    property Timer volumePoll: Timer {
        interval: 2000; repeat: true; running: surfaces.count > 0
        onTriggered: control.refreshVolume()
    }
    // Mode uji (--self-test DIR): ubah ukuran jendela sendiri dan simpan foto.
    property string selfTestDir: ""
    property var androidItem: null

    property int androidWidth: 0
    property int androidHeight: 0

    // Langkah awal: tentukan ukuran layar Android, baru nyalakan Android.
    function startClient() {
        if (androidWidth >= 100 && androidHeight >= 100) {
            applyAndroidSize()
            return
        }
        // Belum tahu ukurannya: maximize sebentar untuk mengukur area penuh.
        win.showMaximized()
        measureTimer.start()
    }
    property Timer measureTimer: Timer {
        interval: 1500
        onTriggered: {
            comp.androidWidth = Math.round(screen.width)
            comp.androidHeight = Math.round(screen.height)
            console.log("[android] ukuran area maximize:", comp.androidWidth, "x", comp.androidHeight)
            control.saveAndroidSize(comp.androidWidth, comp.androidHeight)
            win.showNormal()
            restoreTimer.start()
        }
    }
    // Ukuran jendela baru bisa diatur setelah GNOME selesai un-maximize.
    property Timer restoreTimer: Timer { interval: 500; onTriggered: comp.applyAndroidSize() }
    function applyAndroidSize() {
        control.setOutputMode(output, androidWidth, androidHeight)
        // Jendela biasa: ~70% dari ukuran penuh, perbandingan sisi sama.
        win.width = Math.round(androidWidth * 0.7) + sidebarWidth
        win.height = Math.round(androidHeight * 0.7)
        control.start()
    }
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
            width: comp.screenWidth + comp.sidebarWidth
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
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: sidebar.left
                clip: true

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

            // Menu samping.
            Rectangle {
                id: sidebar
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: comp.sidebarWidth
                color: "#202124"

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 12
                    spacing: 6

                    SideButton {
                        glyph: "+"
                        label: "Vol"
                        onClicked: control.changeVolume(10)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: comp.sidebarWidth
                        horizontalAlignment: Text.AlignHCenter
                        color: control.muted ? "#e5534b" : "#c8ccd0"
                        font.pixelSize: 13
                        text: control.volume < 0 ? "–" : (control.muted ? "Mute" : control.volume + "%")
                    }
                    SideButton {
                        glyph: "−"
                        label: "Vol"
                        onClicked: control.changeVolume(-10)
                    }
                    SideButton {
                        glyph: control.muted ? "🔇" : "🔈"
                        label: control.muted ? "Bunyi" : "Mute"
                        glyphSize: 18
                        onClicked: control.toggleMute()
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

    component SideButton: Rectangle {
        property string glyph
        property string label
        property int glyphSize: 22
        signal clicked()
        width: 48
        height: 48
        radius: 10
        color: sbma.pressed ? "#5a5c61" : (sbma.containsMouse ? "#3c3d41" : "transparent")
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 4
            text: parent.glyph
            color: "white"
            font.pixelSize: parent.glyphSize
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 3
            text: parent.label
            color: "#9aa0a6"
            font.pixelSize: 10
        }
        MouseArea { id: sbma; anchors.fill: parent; hoverEnabled: true; onClicked: parent.clicked() }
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
            surfaces.append({ shellSurface: xdgSurface })
            comp.androidToplevel = toplevel
            // Waydroid memakai ukuran ini untuk layar Android.
            toplevel.sendMaximized(Qt.size(comp.androidWidth, comp.androidHeight))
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
        { name: "01b-volume",        act: function() { control.changeVolume(-10); control.changeVolume(10) }, noGrab: true },
        { name: "02-resize-besar",   act: function() { win.width = Math.round(comp.androidWidth * 0.85) + comp.sidebarWidth; win.height = Math.round(comp.androidHeight * 0.85) } },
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
        interval: 6000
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
