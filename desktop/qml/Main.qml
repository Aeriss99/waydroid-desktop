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
    property int sidebarWidth: 64
    property var androidToplevel: null
    property var androidItem: null

    // Mode uji (--self-test DIR): ubah ukuran jendela sendiri dan simpan foto.
    property string selfTestDir: ""

    // Cek aliran suara Android secara berkala, supaya volume yang dipilih
    // langsung dipakai begitu Android berbunyi.
    property Timer volumePoll: Timer {
        interval: 1500; repeat: true; running: surfaces.count > 0 && !control.frozen
        onTriggered: control.refreshVolume()
    }
    function volumeStep(delta) {
        if (delta === 0) control.toggleMute(); else control.changeVolume(delta)
        volumeOsd.show()
    }

    // ---- Ukuran layar Android ----
    // Waydroid hanya membaca ukuran layar saat Android menyala, jadi ukuran
    // diambil dari area jendela yang di-maximize (sekali, lalu disimpan).
    property int androidWidth: 0
    property int androidHeight: 0

    function startClient() {
        if (androidWidth >= 100 && androidHeight >= 100) {
            applyAndroidSize()
            return
        }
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
        win.width = Math.round(androidWidth * 0.7)
        win.height = Math.round(androidHeight * 0.7)
        control.start()
    }

    // ---- Menutup, restart, kunci layar ----
    // "close" atau "restart": aksi yang menunggu konfirmasi.
    property string pendingAction: ""
    function ask(action) {
        powerMenu.visible = false
        if (surfaces.count === 0 || control.testMode) {
            doAction(action)
            return
        }
        pendingAction = action
        confirm.visible = true
    }
    function doAction(action) {
        confirm.visible = false
        if (action === "close") {
            closeConfirmed = true
            closeNow()
        } else if (action === "restart") {
            // Pakai ukuran tersimpan terbaru (mis. area maximize yang berubah).
            var saved = control.savedAndroidSize()
            if (saved.width >= 100 && saved.height >= 100
                    && (saved.width !== androidWidth || saved.height !== androidHeight)) {
                androidWidth = saved.width
                androidHeight = saved.height
                control.setOutputMode(output, androidWidth, androidHeight)
            }
            control.restart()
        }
    }
    // Sembunyikan jendela dulu supaya terasa langsung tertutup, lalu matikan
    // Android di belakang dan keluar.
    function closeNow() {
        win.visible = false
        control.shutdown()
    }
    function lockScreen() {
        powerMenu.visible = false
        menuOpen = false
        control.freeze()
    }

    // ---- Menu samping melayang ----
    property bool menuOpen: false
    function showMenu() {
        menuOpen = true
        hideTimer.restart()
    }
    property Timer hideTimer: Timer {
        interval: 1500
        onTriggered: if (!sideHover.hovered && !powerMenu.visible) comp.menuOpen = false
    }

    onCreatedChanged: if (created) Qt.callLater(startClient)
    Component.onCompleted: if (created) Qt.callLater(startClient)

    ListModel { id: surfaces }

    // ---- Jendela mengikuti perbandingan sisi Android ----
    // Resolusi Android tetap, jadi kalau jendela ditarik ke bentuk lain akan ada
    // area hitam. Setelah pengguna selesai menarik tepi jendela, ukurannya
    // dirapikan supaya perbandingan sisinya sama (seperti pemutar video).
    readonly property real aspect: androidHeight > 0 ? androidWidth / androidHeight : 0
    property int lastW: 0
    property int lastH: 0
    function windowResized() {
        if (win.visibility === Window.Maximized && androidWidth > 0)
            maximizedCheck.restart()
        if (aspect <= 0 || win.visibility !== Window.Windowed
                || measureTimer.running || restoreTimer.running) {
            lastW = win.width
            lastH = win.height
            return
        }
        snapTimer.restart()
    }
    // Area maximize bisa berubah (dock/panel diubah). Kalau beda dari ukuran
    // Android, simpan ukuran baru supaya Android memakainya saat nyala berikutnya.
    property Timer maximizedCheck: Timer {
        interval: 800
        onTriggered: {
            if (win.visibility !== Window.Maximized)
                return
            var w = Math.round(screen.width), h = Math.round(screen.height)
            if (Math.abs(w - comp.androidWidth) > 2 || Math.abs(h - comp.androidHeight) > 2) {
                console.log("[android] area maximize berubah jadi", w + "x" + h,
                            "- dipakai saat Android dinyalakan berikutnya")
                control.saveAndroidSize(w, h)
            }
        }
    }
    property Timer snapTimer: Timer {
        interval: 350
        onTriggered: {
            var w = win.width, h = win.height
            var dw = Math.abs(w - comp.lastW), dh = Math.abs(h - comp.lastH)
            // Pertahankan sisi yang paling banyak diubah pengguna.
            if (dw >= dh * comp.aspect)
                h = Math.round(w / comp.aspect)
            else
                w = Math.round(h * comp.aspect)
            if (h < win.minimumHeight) { h = win.minimumHeight; w = Math.round(h * comp.aspect) }
            if (w < win.minimumWidth) { w = win.minimumWidth; h = Math.round(w / comp.aspect) }
            comp.lastW = w
            comp.lastH = h
            if (Math.abs(w - win.width) > 1 || Math.abs(h - win.height) > 1) {
                console.log("[jendela] rapikan", win.width + "x" + win.height, "->", w + "x" + h)
                win.width = w
                win.height = h
            }
        }
    }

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
            onWidthChanged: comp.windowResized()
            onHeightChanged: comp.windowResized()

            onClosing: (close) => {
                close.accepted = false
                if (control.busy)
                    return
                if (comp.closeConfirmed) {
                    comp.closeNow()
                    return
                }
                comp.ask("close")
            }

            // Layar Android, selebar jendela. Kalau bentuk jendela berbeda,
            // gambar diskalakan supaya pas; koordinat mouse ikut diskalakan.
            Item {
                id: screen
                anchors.fill: parent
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
                        Component.onCompleted: { takeFocus(); comp.androidItem = this; control.androidShown() }
                        onWidthChanged: console.log("[android] ukuran layar Android:", width, "x", height)
                    }
                }
            }

            // Tepi kanan: arahkan mouse ke sini untuk memunculkan menu.
            // HoverHandler tidak menghalangi mouse ke Android.
            Item {
                id: hotZone
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 6
                HoverHandler { onHoveredChanged: if (hovered) comp.showMenu() }
            }

            // Tab kecil di tepi kanan, tanda bahwa ada menu. Bisa diklik juga.
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 5
                height: 64
                radius: 2.5
                color: "white"
                opacity: comp.menuOpen ? 0 : 0.35
                visible: surfaces.count > 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
                TapHandler {
                    margin: 10
                    onTapped: comp.showMenu()
                }
            }

            Rectangle {
                id: sidebar
                width: comp.sidebarWidth
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                x: comp.menuOpen ? parent.width - width : parent.width
                color: "#e6202124"
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                HoverHandler {
                    id: sideHover
                    onHoveredChanged: if (hovered) hideTimer.stop(); else hideTimer.restart()
                }
                // Tahan klik di area kosong menu supaya tidak tembus ke Android.
                MouseArea { anchors.fill: parent }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 12
                    spacing: 6

                    SideButton {
                        id: powerButton
                        glyph: "⏻"
                        label: "Power"
                        glyphColor: "#ff8a80"
                        onClicked: powerMenu.visible = !powerMenu.visible
                    }
                    Rectangle { width: 40; height: 1; color: "#3c3d41"; anchors.horizontalCenter: parent.horizontalCenter }
                    SideButton {
                        glyph: "+"
                        label: "Vol"
                        onClicked: comp.volumeStep(10)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: comp.sidebarWidth
                        horizontalAlignment: Text.AlignHCenter
                        color: control.muted ? "#e5534b" : "#c8ccd0"
                        font.pixelSize: 13
                        text: control.muted ? "Mute" : control.volume + "%"
                    }
                    SideButton {
                        glyph: "−"
                        label: "Vol"
                        onClicked: comp.volumeStep(-10)
                    }
                    SideButton {
                        glyph: control.muted ? "🔇" : "🔈"
                        label: control.muted ? "Bunyi" : "Mute"
                        glyphSize: 18
                        onClicked: comp.volumeStep(0)
                    }
                }

                SideButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    glyph: "»"
                    label: "Sembunyi"
                    onClicked: { powerMenu.visible = false; comp.menuOpen = false }
                }
            }

            // Pilihan tombol power, muncul di kiri menu samping.
            Rectangle {
                id: powerMenu
                visible: false
                anchors.right: sidebar.left
                anchors.rightMargin: 8
                y: 12
                width: 210
                height: powerCol.implicitHeight + 16
                radius: 10
                color: "#f02b2c2f"
                border.color: "#3c3d41"
                onVisibleChanged: if (!visible) hideTimer.restart()

                Column {
                    id: powerCol
                    anchors.centerIn: parent
                    width: parent.width - 16
                    spacing: 2
                    MenuItem { text: "Kunci layar (tidurkan)"; onClicked: comp.lockScreen() }
                    MenuItem { text: "Restart Android"; onClicked: comp.ask("restart") }
                    MenuItem { text: "Matikan Android"; danger: true; onClicked: comp.ask("close") }
                }
            }

            // Bar volume, muncul sebentar saat tombol volume ditekan.
            Rectangle {
                id: volumeOsd
                function show() { opacity = 1; osdTimer.restart() }
                opacity: 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 24
                width: 320
                height: osdCol.implicitHeight + 24
                radius: 14
                color: "#e6202124"
                Timer { id: osdTimer; interval: 1600; onTriggered: volumeOsd.opacity = 0 }

                Column {
                    id: osdCol
                    anchors.centerIn: parent
                    width: parent.width - 32
                    spacing: 8
                    Row {
                        width: parent.width
                        spacing: 12
                        Text {
                            id: osdIcon
                            text: control.muted ? "🔇" : "🔊"
                            color: "white"
                            font.pixelSize: 20
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        // Bar: 0-100% putih, 100-150% (lebih keras dari normal) oranye.
                        Rectangle {
                            id: osdTrack
                            width: parent.width - osdIcon.width - osdPct.width - 24
                            height: 8
                            radius: 4
                            color: "#4a4b4f"
                            anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                height: parent.height
                                radius: 4
                                width: parent.width * Math.min(control.volume, 150) / 150
                                color: control.muted ? "#80868b" : (control.volume > 100 ? "#f9ab00" : "white")
                                Behavior on width { NumberAnimation { duration: 120 } }
                            }
                            // Tanda 100%.
                            Rectangle { x: parent.width * 100 / 150 - 1; width: 2; height: 14; y: -3; color: "#9aa0a6" }
                        }
                        Text {
                            id: osdPct
                            width: 52
                            horizontalAlignment: Text.AlignRight
                            text: control.muted ? "Mute" : control.volume + "%"
                            color: "white"
                            font.pixelSize: 16
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    Text {
                        visible: !control.soundActive
                        width: parent.width
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        text: "Android sedang tidak berbunyi. Volume ini dipakai begitu ada suara."
                        color: "#9aa0a6"
                        font.pixelSize: 12
                    }
                }
            }

            // Layar terkunci: Android dibekukan. Klik untuk membangunkan.
            Rectangle {
                id: lockOverlay
                visible: control.frozen
                anchors.fill: parent
                color: "#e6000000"
                MouseArea { anchors.fill: parent; onClicked: control.unfreeze() }
                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "⏻"
                        color: "#9aa0a6"
                        font.pixelSize: 48
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Android sedang tidur"
                        color: "white"
                        font.pixelSize: 20
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Klik di mana saja untuk membangunkan"
                        color: "#9aa0a6"
                        font.pixelSize: 14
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

            // Konfirmasi sebelum mematikan atau restart: progres game bisa hilang.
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
                            text: comp.pendingAction === "restart"
                                  ? "Restart Android?\n\nSimpan progres game dulu. Android akan dimatikan lalu dinyalakan lagi."
                                  : "Matikan Android?\n\nSimpan progres game dulu. Sesi Waydroid akan dimatikan dan jendela ditutup."
                        }
                        Row {
                            spacing: 12
                            anchors.right: parent.right
                            DialogButton {
                                label: "Batal"
                                onClicked: confirm.visible = false
                            }
                            DialogButton {
                                label: comp.pendingAction === "restart" ? "Restart" : "Matikan"
                                accent: true
                                onClicked: comp.doAction(comp.pendingAction)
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
        property color glyphColor: "white"
        signal clicked()
        width: 52
        height: 50
        radius: 10
        color: sbma.pressed ? "#5a5c61" : (sbma.containsMouse ? "#3c3d41" : "transparent")
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 4
            text: parent.glyph
            color: parent.glyphColor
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

    component MenuItem: Rectangle {
        property string text
        property bool danger: false
        signal clicked()
        width: parent ? parent.width : 190
        height: 38
        radius: 6
        color: mima.containsMouse ? "#3c3d41" : "transparent"
        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 12
            text: parent.text
            color: parent.danger ? "#ff8a80" : "white"
            font.pixelSize: 14
        }
        MouseArea { id: mima; anchors.fill: parent; hoverEnabled: true; onClicked: parent.clicked() }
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
        { name: "01-normal",          act: function() {} },
        { name: "02-menu-terbuka",    act: function() { comp.showMenu(); hideTimer.stop() } },
        { name: "02b-volume-turun",   act: function() { comp.volumeStep(-10); comp.volumeStep(-10) }, wait: 800 },
        { name: "02c-volume-naik",    act: function() { comp.volumeStep(10); comp.volumeStep(10) }, wait: 800 },
        { name: "03-menu-power",      act: function() { powerMenu.visible = true } },
        { name: "04-menu-sembunyi",   act: function() { powerMenu.visible = false; comp.menuOpen = false } },
        { name: "05-kunci-layar",     act: function() { comp.lockScreen() } },
        { name: "06-bangun",          act: function() { control.unfreeze() } },
        { name: "07-maximized",       act: function() { win.showMaximized() } },
        { name: "07b-normal",         act: function() { win.showNormal() } },
        { name: "07c-tarik-900x700",  act: function() { win.width = 900; win.height = 700 } },
        { name: "07d-tarik-tinggi",   act: function() { win.height = 300 } },
        { name: "08-restart",         act: function() { comp.doAction("restart") }, wait: 45000 },
        { name: "08b-maximized",      act: function() { win.showMaximized() } },
        { name: "09-minimized",       act: function() { win.showMinimized() }, noGrab: true }
    ]
    function selfTestLog(name) {
        var a = androidItem
        console.log("[selftest]", name, "jendela", win.width + "x" + win.height,
                    "visibility", win.visibility, "menu", menuOpen, "tidur", control.frozen, "surface", surfaces.count,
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
            var ok = win.contentItem.grabToImage(function(r) {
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
        var step = selfTestSteps[selfTestStep]
        step.act()
        selfTestWait.interval = step.wait ? step.wait : 6000
        selfTestWait.start()
    }
}
