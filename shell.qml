import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: main

    property bool isOpen: false
    visible: main.isOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    aboveWindows: true
    exclusionMode: "Ignore"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: main.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    IpcHandler {
        target: "selector-v2"
        function toggle() {
            main.isOpen = !main.isOpen
            if (main.isOpen) {
                keyHandler.forceActiveFocus()
            }
        }
        function open() {
            main.isOpen = true
            keyHandler.forceActiveFocus()
        }
        function close() {
            main.isOpen = false
        }
    }

    readonly property string jsonPath: Quickshell.env("HOME") + "/.cache/quickshell/wallpapers.json"
    readonly property string currentWallpaperPathFile: Quickshell.env("HOME") + "/.cache/current-wallpaper-path"
    readonly property string modeFilePath: Quickshell.env("HOME") + "/.cache/wallpaper-mode"
    readonly property string swapScript: Quickshell.env("HOME") + "/.local/bin/wallpaper-swap"

    ListModel { id: staticModel }
    ListModel { id: displayModel }

    property real animatedIndex: 0
    property int activeTab: 0
    property bool enableAnimation: true
    property string lastParsedText: ""
    property bool initialSyncDone: false
    property string originalWallpaperPath: ""
    property bool isAppliedConfirmed: false

    // Selected index synchronized with center card
    readonly property int selectedIndex: {
        var count = displayModel.count
        if (count <= 0) return 0
        var idx = Math.floor(animatedIndex + 0.5) % count
        return idx < 0 ? idx + count : idx
    }

    // =========================================================================
    // 🎛️ PARAMETER KONTROL GULIRAN & PANTULAN (WALLPAPER SELECTOR V2 CONFIG)
    // =========================================================================

    // 1. KONTROL KELANCARAN GULIRAN (SCROLL RESPONSIVENESS)
    // Kecepatan pergeseran kartu (ms). Nilai lebih kecil = guliran terasa RINGAN & CEPAT.
    // Contoh nilai: 180 (sangat ringan/responsif), 200 (default ideal), 350 (sedang), 500 (lambat/berat)
    property int scrollTransitionDuration: 200

    // Kurva pergeseran: Easing.OutCubic, Easing.OutExpo, Easing.OutQuad
    property int scrollEasingType: Easing.OutCubic

    // 2. KONTROL EFEK PANTULAN DINAMIS (1-SIDED SOFT BOUNCE PARAMETERS V2)
    property bool enableBounceEffect: true           // True = Aktifkan efek pantulan
    property bool enableVelocityBounce: true          // True = Aktifkan penyesuaian kelajuan
    property real baseBounceCompress: 135.0          // 📐 Jarak kompresi memendek horizontal (px) pada V2
    property real minBounceCompress: 65.0            // Jarak kompresi minimal saat digulir pelan
    property real maxBounceCompress: 200.0           // Jarak kompresi maksimal saat digulir sangat cepat
    property real bounceOvershootFactor: 1.8         // 🌀 Daya pegas membal (Multi-stage spring overshoot 1.8)

    // Dynamic Bounce Internal State
    property real bounceLeft: 0
    property real bounceRight: 0
    property real lastScrollTimestamp: 0

    // Multi-Stage Soft Spring Oscillation (1-Sided Soft Bounce)
    SequentialAnimation {
        id: softBounceLeftSeq
        running: false
        // Tahap 1 (0-90ms): Memendek cepat pada sisi kiri (135px) (Easing.OutCubic)
        NumberAnimation { id: bounceLeftAnim1; target: main; property: "bounceLeft"; to: 135; duration: 90; easing.type: Easing.OutCubic }
        // Tahap 2 (90-230ms): Meregang membal melampaui posisi normal (-30px) (Easing.OutQuad)
        NumberAnimation { id: bounceLeftAnim2; target: main; property: "bounceLeft"; to: -30; duration: 140; easing.type: Easing.OutQuad }
        // Tahap 3 (230-350ms): Memantul halus mengunci ke posisi presisi 0 (Easing.OutBack overshoot 1.8)
        NumberAnimation { id: bounceLeftAnim3; target: main; property: "bounceLeft"; to: 0; duration: 120; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
    }

    SequentialAnimation {
        id: softBounceRightSeq
        running: false
        // Tahap 1 (0-90ms): Memendek cepat pada sisi kanan (135px) (Easing.OutCubic)
        NumberAnimation { id: bounceRightAnim1; target: main; property: "bounceRight"; to: 135; duration: 90; easing.type: Easing.OutCubic }
        // Tahap 2 (90-230ms): Meregang membal melampaui posisi normal (-30px) (Easing.OutQuad)
        NumberAnimation { id: bounceRightAnim2; target: main; property: "bounceRight"; to: -30; duration: 140; easing.type: Easing.OutQuad }
        // Tahap 3 (230-350ms): Memantul halus mengunci ke posisi presisi 0 (Easing.OutBack overshoot 1.8)
        NumberAnimation { id: bounceRightAnim3; target: main; property: "bounceRight"; to: 0; duration: 120; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
    }

    function triggerBounce(direction) {
        if (!enableVelocityBounce && !enableBounceEffect) return

        var now = Date.now()
        var timeDelta = main.lastScrollTimestamp > 0 ? (now - main.lastScrollTimestamp) : 300
        main.lastScrollTimestamp = now

        var velocityScale = 1.0
        if (timeDelta < 80) {
            velocityScale = 1.5
        } else if (timeDelta < 140) {
            velocityScale = 1.2
        } else if (timeDelta < 240) {
            velocityScale = 1.0
        } else {
            velocityScale = 0.85
        }

        var compressVal = Math.min(maxBounceCompress, Math.max(minBounceCompress, baseBounceCompress * velocityScale))
        var overshootVal = bounceOvershootFactor

        if (direction > 0) { // Scrolling Right
            softBounceRightSeq.stop()
            main.bounceRight = 0

            bounceLeftAnim1.to = compressVal
            bounceLeftAnim2.to = -compressVal * 0.22
            bounceLeftAnim3.easing.overshoot = overshootVal

            softBounceLeftSeq.restart()
        } else if (direction < 0) { // Scrolling Left
            softBounceLeftSeq.stop()
            main.bounceLeft = 0

            bounceRightAnim1.to = compressVal
            bounceRightAnim2.to = -compressVal * 0.22
            bounceRightAnim3.easing.overshoot = overshootVal

            softBounceRightSeq.restart()
        }
    }

    Behavior on animatedIndex {
        enabled: main.enableAnimation
        NumberAnimation {
            duration: main.scrollTransitionDuration
            easing.type: main.scrollEasingType
        }
    }

    Timer {
        id: previewDebounceTimer
        interval: 150
        repeat: false
        property string targetPath: ""
        onTriggered: {
            if (targetPath && main.isOpen) {
                Quickshell.execDetached([swapScript, targetPath])
            }
        }
    }

    function cleanPath(p) {
        if (!p) return ""
        var str = p.toString().trim()
        if (str.indexOf("file://") === 0) str = str.substring(7)
        return str
    }

    onSelectedIndexChanged: {
        if (!main.isOpen || displayModel.count === 0) return
        var item = displayModel.get(selectedIndex)
        if (item && item.path) {
            var curActive = cleanPath(currentWallpaperFileView.text())
            var selPath = cleanPath(item.path)
            if (selPath !== "" && selPath !== curActive) {
                previewDebounceTimer.targetPath = item.path
                previewDebounceTimer.restart()
            }
        }
    }

    onIsOpenChanged: {
        if (main.isOpen) {
            if (keyHandler) keyHandler.forceActiveFocus()

            // 1. Remember original wallpaper before previewing (backup snapshot)
            var currentTxt = (currentWallpaperFileView.text() || "").trim()
            if (currentTxt !== "") {
                main.originalWallpaperPath = currentTxt
            }
            main.isAppliedConfirmed = false

            // 2. Synchronize center card selection to current wallpaper ONCE when opened
            main.initialSyncDone = true
            syncSelectionToActiveWallpaper()
        } else {
            // 3. Revert to original wallpaper if user exited without confirming (Enter/Space/Click)
            revertToOriginalWallpaper()
            main.initialSyncDone = false
        }
    }

    FileView {
        id: jsonFileView
        path: main.jsonPath
        watchChanges: true
        onFileChanged: parseWallpapers()
        onTextChanged: parseWallpapers()
    }

    FileView {
        id: currentWallpaperFileView
        path: main.currentWallpaperPathFile
        watchChanges: true
        onFileChanged: {
            if (!main.isOpen) {
                var txt = (text() || "").trim()
                if (txt !== "") main.originalWallpaperPath = txt
            }
        }
        onTextChanged: {
            if (!main.isOpen) {
                var txt = (text() || "").trim()
                if (txt !== "") main.originalWallpaperPath = txt
            }
            if (!main.initialSyncDone && main.isOpen) {
                main.initialSyncDone = true
                syncSelectionToActiveWallpaper()
            }
        }
    }

    FileView {
        id: modeFileView
        path: main.modeFilePath
        watchChanges: true
        onTextChanged: {
            if (!main.initialSyncDone && main.isOpen) {
                main.initialSyncDone = true
                syncSelectionToActiveWallpaper()
            }
        }
    }

    Component.onCompleted: {
        keyHandler.forceActiveFocus()
        parseWallpapers()
        if (staticModel.count === 0) {
            scanProcess.running = true
        }
    }

    Process {
        id: scanProcess
        command: ["bash", Quickshell.env("HOME") + "/.config/quickshell/hyprquickpaper/scan-wallpapers.sh"]
        onExited: {
            parseWallpapers()
        }
    }

    function parseWallpapers() {
        var rawText = jsonFileView.text()
        if (!rawText || rawText.trim() === "" || rawText === lastParsedText) return
        lastParsedText = rawText
        try {
            var data = JSON.parse(rawText)
            staticModel.clear()
            for (var i = 0; i < data.length; i++) {
                var item = data[i]
                var itemType = (item.type || "static").toLowerCase()
                var pathStr = (item.path || "").toLowerCase()
                
                var isVideo = pathStr.endsWith(".mp4") || pathStr.endsWith(".mkv") || pathStr.endsWith(".webm")
                if (itemType !== "live" && !isVideo) {
                    var ext = "JPG"
                    if (pathStr.endsWith(".png")) ext = "PNG"
                    else if (pathStr.endsWith(".jpeg")) ext = "JPEG"
                    else if (pathStr.endsWith(".webp")) ext = "WEBP"

                    staticModel.append({
                        "path": item.path || "",
                        "name": item.name || "wallpaper",
                        "ext": ext,
                        "thumb": item.thumb || item.path || ""
                    })
                }
            }
            updateDisplayModel()
        } catch (e) {
            console.log("Error parsing wallpapers JSON in V2:", e)
        }
    }

    function updateDisplayModel() {
        displayModel.clear()
        for (var i = 0; i < staticModel.count; i++) {
            displayModel.append(staticModel.get(i))
        }
        syncSelectionToActiveWallpaper()
    }

    function syncSelectionToActiveWallpaper() {
        var count = displayModel.count
        enableAnimation = false
        if (count > 0) {
            var activePath = cleanPath(currentWallpaperFileView.text())
            var mode = (modeFileView.text() || "").trim()

            var targetActivePath = ""
            if (mode === "static" || mode === "") {
                targetActivePath = activePath
            }

            var foundIndex = -1
            if (targetActivePath !== "") {
                for (var i = 0; i < count; i++) {
                    var item = displayModel.get(i)
                    if (item && item.path && cleanPath(item.path) === targetActivePath) {
                        foundIndex = i
                        break
                    }
                }
            }

            var targetIndex = (foundIndex >= 0) ? foundIndex : Math.floor(count / 2)
            animatedIndex = targetIndex
        } else {
            animatedIndex = 0
        }
        enableAnimation = true
    }

    function selectNext() {
        var count = displayModel.count
        if (count === 0) return
        triggerBounce(1)
        enableAnimation = true
        animatedIndex = Math.round(animatedIndex) + 1
    }

    function selectPrev() {
        var count = displayModel.count
        if (count === 0) return
        triggerBounce(-1)
        enableAnimation = true
        animatedIndex = Math.round(animatedIndex) - 1
    }

    function revertToOriginalWallpaper() {
        previewDebounceTimer.stop()
        previewDebounceTimer.targetPath = ""
        if (!main.isAppliedConfirmed && main.originalWallpaperPath !== "") {
            var origPath = cleanPath(main.originalWallpaperPath)
            if (origPath !== "") {
                Quickshell.execDetached([swapScript, origPath])
            }
        }
    }

    function activateWallpaper(path) {
        if (!path) return
        previewDebounceTimer.stop()
        previewDebounceTimer.targetPath = ""
        main.isAppliedConfirmed = true
        var target = cleanPath(path)
        Quickshell.execDetached([swapScript, target])
        main.isOpen = false
    }

    function activateRandomWallpaper() {
        var count = displayModel.count
        if (count === 0) return
        var randIdx = Math.floor(Math.random() * count)
        var item = displayModel.get(randIdx)
        if (item && item.path) {
            activateWallpaper(item.path)
        }
    }

    // Overlay Crystal Clear Backdrop
    Rectangle {
        anchors.fill: parent
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: main.isOpen = false
        }
    }

    // Keyboard Shortcuts (Guaranteed Window-Level Keyboard Navigation)
    Shortcut { sequence: "Left"; enabled: main.isOpen; onActivated: selectPrev() }
    Shortcut { sequence: "Right"; enabled: main.isOpen; onActivated: selectNext() }
    Shortcut { sequence: "H"; enabled: main.isOpen; onActivated: selectPrev() }
    Shortcut { sequence: "L"; enabled: main.isOpen; onActivated: selectNext() }
    Shortcut { sequence: "A"; enabled: main.isOpen; onActivated: selectPrev() }
    Shortcut { sequence: "D"; enabled: main.isOpen; onActivated: selectNext() }
    Shortcut { sequence: "Escape"; enabled: main.isOpen; onActivated: main.isOpen = false }
    Shortcut { sequence: "Q"; enabled: main.isOpen; onActivated: main.isOpen = false }
    Shortcut { sequence: "Return"; enabled: main.isOpen; onActivated: {
        if (displayModel.count > 0) {
            var item = displayModel.get(main.selectedIndex)
            if (item && item.path) activateWallpaper(item.path)
        }
    }}
    Shortcut { sequence: "Space"; enabled: main.isOpen; onActivated: {
        if (displayModel.count > 0) {
            var item = displayModel.get(main.selectedIndex)
            if (item && item.path) activateWallpaper(item.path)
        }
    }}
    Shortcut { sequence: "R"; enabled: main.isOpen; onActivated: activateRandomWallpaper() }

    // Keyboard Controller Item Fallback
    Item {
        id: keyHandler
        anchors.fill: parent
        focus: true

        Component.onCompleted: keyHandler.forceActiveFocus()

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                main.isOpen = false
                event.accepted = true
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H || event.key === Qt.Key_A) {
                selectPrev()
                event.accepted = true
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_D) {
                selectNext()
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Space) {
                if (displayModel.count > 0) {
                    var item = displayModel.get(main.selectedIndex)
                    if (item && item.path) activateWallpaper(item.path)
                }
                event.accepted = true
            } else if (event.key === Qt.Key_R) {
                activateRandomWallpaper()
                event.accepted = true
            }
        }
    }

    // Drag & Scroll Mouse Area
    MouseArea {
        id: dragArea
        anchors.fill: parent

        property real dragStartX: 0
        property real initialIndex: 0
        property bool isDragging: false
        property real lastMouseX: 0
        property real lastMouseTime: 0

        onPressed: function(mouse) {
            keyHandler.forceActiveFocus()
            dragStartX = mouse.x
            lastMouseX = mouse.x
            lastMouseTime = Date.now()
            initialIndex = main.animatedIndex
            isDragging = true
            main.enableAnimation = false
        }

        onPositionChanged: function(mouse) {
            if (!isDragging) return
            var now = Date.now()
            var dt = Math.max(1, now - lastMouseTime)
            var mouseSpeed = Math.abs(mouse.x - lastMouseX) / dt
            lastMouseX = mouse.x
            lastMouseTime = now

            var deltaX = mouse.x - dragStartX
            var indexDelta = -deltaX / 140.0

            var dynamicDragCompress = Math.min(main.maxBounceCompress, Math.max(main.minBounceCompress, mouseSpeed * 65.0))
            var dynamicDragHeight = Math.min(50, Math.max(12, mouseSpeed * 18.0))

            if (deltaX < 0) {
                main.bounceLeft = dynamicDragCompress
                main.bounceHeight = dynamicDragHeight
                main.bounceRight = 0
            } else if (deltaX > 0) {
                main.bounceRight = dynamicDragCompress
                main.bounceHeight = dynamicDragHeight
                main.bounceLeft = 0
            }
            main.animatedIndex = initialIndex + indexDelta
        }

        onReleased: function(mouse) {
            if (isDragging) {
                isDragging = false
                main.enableAnimation = true
                var targetIdx = Math.round(main.animatedIndex)
                if (targetIdx > initialIndex) triggerBounce(1)
                else if (targetIdx < initialIndex) triggerBounce(-1)
                else {
                    softBounceLeftSeq.restart()
                    softBounceRightSeq.restart()
                }
                main.animatedIndex = targetIdx
            }
        }

        onWheel: function(wheel) {
            var delta = 0
            if (wheel.angleDelta.y !== 0) delta = wheel.angleDelta.y
            else if (wheel.angleDelta.x !== 0) delta = -wheel.angleDelta.x

            if (delta < 0) selectNext()
            else if (delta > 0) selectPrev()
        }
    }

    // Main UI Wrapper
    Item {
        anchors.fill: parent

        // Skewed Parallel Cards Carousel Section
        Item {
            id: carouselContainer
            anchors.fill: parent

            Repeater {
                model: 13

                delegate: Item {
                    id: delegateItem

                    readonly property int totalCount: displayModel.count
                    readonly property int rawSlotIndex: Math.floor((main.animatedIndex - index + 6.5) / 13) * 13 + index

                    readonly property int cardModelIndex: {
                        if (totalCount <= 0) return 0
                        var idx = rawSlotIndex % totalCount
                        return idx < 0 ? idx + totalCount : idx
                    }

                    readonly property var cardData: (totalCount > 0 && cardModelIndex >= 0 && cardModelIndex < totalCount) ? displayModel.get(cardModelIndex) : null

                    readonly property real slotDelta: rawSlotIndex - main.animatedIndex
                    readonly property real diffFromCenter: Math.abs(slotDelta)
                    readonly property real rawCenterFactor: Math.max(0.0, 1.0 - Math.min(1.0, diffFromCenter))
                    // Smooth Sine-based center factor for fluid slider scaling (0.0 at side -> 1.0 at center)
                    readonly property real centerFactor: Math.sin(rawCenterFactor * Math.PI / 2.0)
                    readonly property bool isTargetCenter: rawSlotIndex === Math.round(main.animatedIndex)
                    readonly property bool isCenter: diffFromCenter < 0.5

                    // Uniform Card Height (Tinggi preview besar samakan dengan gambar kecil = 295px)
                    readonly property real cardHeight: 295
                    readonly property real baseCardWidth: 85 + centerFactor * 455

                    // Pure 1-Sided Soft Bounce Offsets: ONLY the target center preview card compresses on active edge
                    readonly property real centerLeftCompress: isTargetCenter ? main.bounceLeft : 0
                    readonly property real centerRightCompress: isTargetCenter ? main.bounceRight : 0

                    // Side card position shift to keep gap constant with center card's bouncing edges
                    readonly property real sideShift: {
                        if (slotDelta < -0.4) return main.bounceLeft
                        if (slotDelta > 0.4) return -main.bounceRight
                        return 0
                    }

                    readonly property real cardWidth: Math.max(30, baseCardWidth - centerLeftCompress - centerRightCompress)

                    // Close Parallel Step Offset (firstStep = 325.0, otherStep = 115.0)
                    readonly property real stepOffset: {
                        if (diffFromCenter === 0) return 0
                        var sign = slotDelta > 0 ? 1 : -1
                        if (diffFromCenter <= 1.0) {
                            return sign * diffFromCenter * 325.0
                        } else {
                            return sign * (325.0 + (diffFromCenter - 1.0) * 115.0)
                        }
                    }

                    width: cardWidth
                    height: cardHeight

                    readonly property real baseX: (carouselContainer.width / 2 - baseCardWidth / 2) + stepOffset

                    x: baseX + centerLeftCompress + sideShift
                    y: (carouselContainer.height / 2 - height / 2)

                    z: Math.round(1000 - diffFromCenter * 100)
                    visible: totalCount > 0 && opacity > 0.01

                    // Gentle, highly legible card opacity falloff: side cards remain clear and solid, fading softly at outer edges
                    opacity: Math.max(0.0, Math.min(1.0, 1.0 - Math.pow(diffFromCenter / 5.8, 1.4)))

                    // ALL cards (center & side cards) use the exact same parallel slant (-0.16)
                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(
                            1, -0.16, 0, 0,
                            0,  1,    0, 0,
                            0,  0,    1, 0,
                            0,  0,    0, 1
                        )
                    }

                    Rectangle {
                        id: cardContent
                        anchors.fill: parent
                        color: "transparent"
                        border.color: isCenter ? "#4ed0db" : "transparent"
                        border.width: isCenter ? 2.5 : 0

                        // Wallpaper Thumbnail Image
                        Image {
                            anchors.fill: parent
                            source: (delegateItem.cardData && delegateItem.cardData.thumb) ? (delegateItem.cardData.thumb.indexOf("file://") === 0 ? delegateItem.cardData.thumb : "file://" + delegateItem.cardData.thumb) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                        }

                        // Dark Gradient Mask Overlay
                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 48
                                color: "#80000000"
                                visible: isCenter
                            }
                        }

                        // Top Title Pill Badge (Active Center Card) - JetBrains Mono Font
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.topMargin: 12
                            anchors.leftMargin: 14
                            height: 26
                            width: titleText.implicitWidth + 24
                            radius: 13
                            color: "#d511151e"
                            border.color: "#40ffffff"
                            border.width: 1
                            visible: isCenter && delegateItem.cardData !== null

                            Text {
                                id: titleText
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 1
                                text: delegateItem.cardData ? delegateItem.cardData.name : ""
                                color: "#ffffff"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        // Extension Format Badge (Top Right: JPG, PNG, WEBP) - JetBrains Mono Font
                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 10
                            anchors.rightMargin: 10
                            height: 22
                            width: extText.implicitWidth + 16
                            radius: 6
                            color: "#d511151e"
                            border.color: "#40ffffff"
                            border.width: 1

                            Text {
                                id: extText
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 1
                                text: delegateItem.cardData ? delegateItem.cardData.ext : "JPG"
                                color: "#ffffff"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        // Card Click Handler
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (isCenter) {
                                    if (delegateItem.cardData && delegateItem.cardData.path) {
                                        activateWallpaper(delegateItem.cardData.path)
                                    }
                                } else {
                                    var dir = delegateItem.rawSlotIndex > main.animatedIndex ? 1 : -1
                                    triggerBounce(dir)
                                    main.enableAnimation = true
                                    main.animatedIndex = delegateItem.rawSlotIndex
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
