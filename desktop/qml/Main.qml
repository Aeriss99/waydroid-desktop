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
                        Component.onCompleted: takeFocus()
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
}
