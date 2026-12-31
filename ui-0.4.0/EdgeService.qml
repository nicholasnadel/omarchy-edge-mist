import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import "Preferences.js" as Pref

Item {
    id: root
    property var shell: null
    property var prefs: Pref.defaults()
    property bool saveFailed: false
    property bool hasBindings: false
    property bool hasFloatUp: false
    property bool bindingFailed: false
    property bool floatFailed: false
    readonly property bool installing: bindingInstaller.running
    function installBindings() {
        if (!hasBindings) configureBindings(false, false)
    }
    function configureBindings(up, remove) {
        if (installing) return
        bindingFailed = floatFailed = false
        bindingInstaller.up = up
        let command = ["/usr/bin/python", "-B", Qt.resolvedUrl("../bindings.py").toString().replace(/^file:\/\//,"")]
        if (up) command.push("--float-up")
        if (up && remove) command.push("--remove")
        bindingInstaller.command = command
        bindingInstaller.running = true
    }
    Process {
        id: bindingInstaller
        property bool up: false
        onExited: code => {
            if (up) root.floatFailed = code !== 0
            else root.bindingFailed = code !== 0
            inputFile.reload()
        }
    }
    property string socketPath: ""
    property string health: "starting"
    readonly property string home: Quickshell.env("HOME")
    readonly property string helperPath: Qt.resolvedUrl("../bridge").toString().replace(/^file:\/\//,"")
    function save(next) {
        prefs = Pref.normalize(next)
        saveFailed = false
        config.setText(JSON.stringify(prefs) + "\n")
    }
    function change(key, value) {
        if (!Object.prototype.hasOwnProperty.call(Pref.defaults(), key)) return
        let next = Object.assign({}, prefs)
        next[key] = value
        save(next)
    }
    function connectBridge(build) {
        if (helper.running) return
        health = build ? "building" : "starting"
        helper.command = ["/usr/bin/bash", helperPath, build ? "build" : "attach"]
        helper.running = true
    }
    FileView {
        id: config
        path: root.home + "/.config/omarchy/edge-mist.json"
        printErrors: false
        atomicWrites: true
        blockWrites: true
        onLoaded: {
            try { root.prefs = Pref.normalize(JSON.parse(text().slice(0,2048))) }
            catch (e) { root.saveFailed = true }
        }
        onSaveFailed: root.saveFailed = true
    }
    FileView {
        id: inputFile
        path: root.home + "/.config/hypr/input.lua"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root.hasBindings = text().includes("-- Edge Mist horizontal bindings (begin)")
            root.hasFloatUp = text().includes("-- Edge Mist float up (begin)") &&
                              text().includes("-- Edge Mist float up (end)")
        }
        onLoadFailed: {
            root.hasBindings = false
            root.hasFloatUp = false
        }
    }
    Process {
        id: helper
        stdout: StdioCollector { id: reply }
        onExited: code => {
            const pid = reply.text.trim()
            if (code === 0 && /^[0-9]+$/.test(pid)) {
                root.socketPath = Quickshell.env("XDG_RUNTIME_DIR") + "/edge-mist-" + pid + ".sock"
                root.health = "ready"
            } else root.health = code === 4 ? "missing" : code === 3 ? "needsLogin" : "error"
        }
    }
    Component.onCompleted: connectBridge(false)
    ShellIpc {
        target: "io.github.nicholasnadel.edge-mist"
        function status(): string {
            return JSON.stringify({version:"0.4.0", health:root.health, bindings:root.hasBindings, floatUp:root.hasFloatUp, scroll:root.scrollActive, scrollBusy:root.scrollBusy, scrollFailed:root.scrollFailed, socket:server.active, prefs:root.prefs})
        }
        // Omarchy forwards command arguments as text, including "false".
        function scroll(enabled: string): void {
            if (enabled === "true" || enabled === "false") root.setScroll(enabled === "true")
        }
        function pause(): void { root.change("active",false) }
        function resume(): void { root.change("active",true) }
    }
    property int edge: -1
    property int fingers: 0
    property bool four: false
    property real dx: 0
    property real dy: 0
    property real lastMs: 0
    property real distance: 0
    property real speed: 0
    property real phase: 1.3
    property real fade: 0
    property bool ending: false
    property string target: ""
    property var origin: null
    property var captured: null
    property int monitorId: -1
    readonly property var focused: Hyprland.toplevels.values.find(t =>
        t.wayland && t.wayland === ToplevelManager.activeToplevel) || null
    property int workspace: 0
    property bool reversed: false
    readonly property bool sideEdge: edge < 2
    property bool scrollActive: false
    property bool scrollFailed: false
    readonly property bool scrollBusy: scrollProcess.running && !scrollActive
    readonly property bool canScroll: health === "ready" && hasBindings && prefs.natural &&
                                      prefs.active && prefs.four && !Style.reduceMotion && !installing
    function setScroll(on) {
        if (on && canScroll && !scrollProcess.running) {
            scrollFailed = false
            scrollProcess.running = true
        } else if (!on && scrollProcess.running) {
            scrollActive = false
            scrollProcess.write("stop\n")
        }
    }
    onCanScrollChanged: if (!canScroll && scrollProcess.running) setScroll(false)
    Process {
        id: scrollProcess
        command: ["/usr/bin/python", "-B", Qt.resolvedUrl("../carry/session.py").toString().replace(/^file:\/\//,"")]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => { if (line.trim() === "ready") root.scrollActive = true }
        }
        onExited: code => {
            root.scrollActive = false
            root.scrollFailed = code !== 0
        }
    }
    // The compositor owns horizontal window motion. Geometry can arrive
    // after the first frame and Edges mode never requests it.
    readonly property bool scrolling: scrollActive && four && (edge === 0 || edge === 1)
    readonly property bool framed: four && !scrolling && prefs.feedback !== 0 && !!origin
    readonly property bool guided: prefs.feedback === 2
    property bool consoleOpen: false
    property real hintOpacity: 0

    // Keep brief flicks readable without keeping the effect running.
    Timer {
        id: hintHold
        interval: 340
        onTriggered: if (root.ending) root.fadeHint()
    }
    NumberAnimation {
        id: hintFade
        target: root
        property: "hintOpacity"
        to: 0
        duration: Style.duration(140)
    }
    function fadeHint() {
        if (Style.reduceMotion) hintOpacity = 0
        else if (hintOpacity > 0) hintFade.start()
    }
    function clearHint() {
        hintHold.stop()
        hintFade.stop()
        hintOpacity = 0
    }
    onGuidedChanged: if (!guided) clearHint()

    // Capture the original frame before the compositor moves or resizes it.
    // Never chase a new focus during release.
    function capture() {
        const monitor = Hyprland.focusedMonitor
        target = monitor?.name ?? ""
        consoleOpen = monitor?.lastIpcObject?.specialWorkspace?.name === "special:qconsole"
        const current = monitor?.activeWorkspace
        workspace = Hyprland.monitors.values.length === 1 && current && current.name === String(current.id)
            ? current.id : 0
        reversed = hasBindings && prefs.natural
        captured = null
        origin = null
        if (!four || prefs.feedback === 0 || !prefs.four || !monitor || !output) return
        monitorId = monitor.id
        captured = focused
        origin = Pref.frame(captured?.lastIpcObject,monitorId,output)
        Hyprland.refreshToplevels()
    }
    // A drag or resize can leave cached bounds stale. Accept the refresh for
    // this window only, before a fullscreen transition changes its mode.
    Connections {
        target: root.captured
        function onLastIpcObjectChanged() {
            if (!root.captured || !root.output || !root.fingers) return
            const rect = Pref.frame(root.captured.lastIpcObject,root.monitorId,root.output)
            if (rect && (!root.origin || rect.full === root.origin.full)) root.origin = rect
        }
    }

    // Measure along the actual swipe, but light the incoming workspace's edge.
    readonly property int displayEdge: Pref.displayEdge(prefs,edge)
    readonly property var output: Quickshell.screens.find(s => s.name === target) || Quickshell.screens[0] || null

    readonly property string themeDir: (Quickshell.env("XDG_STATE_HOME") ||
        Quickshell.env("HOME") + "/.local/state") + "/omarchy/current"
    property var colors: ({})
    function loadPalette(raw) {
        let next = {}
        for (let line of raw.split("\n")) {
            let match = line.match(/^\s*([a-z_]+)\s*=\s*["'](#[0-9a-fA-F]{6})["']/)
            if (match) next[match[1]] = match[2]
        }
        if (next.accent || next.blue) colors = next
    }
    FileView {
        id: palette
        path: root.themeDir + "/theme/colors.toml"
        watchChanges: true
        printErrors: false
        onLoaded: root.loadPalette(text())
        onFileChanged: settle.restart()
    }
    // Omarchy can swap the whole theme directory during a theme change.
    FileView {
        path: root.themeDir + "/theme.generation"
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); settle.restart() }
    }
    Timer { id: settle; interval: 100; onTriggered: palette.reload() }

    function packet(line) {
        let a = line.trim().split(" ").map(Number)
        if (a.length !== 4 || !a.every(Number.isFinite)) return
        let n = a[0], ms = a[1]
        if (n === 0) {
            release(a[2] !== 0)
            return
        }
        if ((n !== 3 && n !== 4) || !prefs.active) return
        if (a[2] === 0 && a[3] === 0 && (ending || !fingers || n !== fingers)) {
            clearHint()
            ending = false
            edge = -1
            fingers = n
            four = n === 4
            distance = speed = fade = dx = dy = 0
            lastMs = ms
            capture()
            return
        }
        if (n !== fingers || ending) return
        let dt = Math.min(50, Math.max(2, (ms - lastMs) >>> 0))
        lastMs = ms
        dx += a[2] / 1000
        dy += a[3] / 1000
        if (edge < 0) {
            // Match Hyprland's direction lock at the first 5 units of motion.
            if (Math.max(Math.abs(dx),Math.abs(dy)) < 5) return
            if (Math.abs(dx) > Math.abs(dy)) edge = dx < 0 ? 0 : 1
            else if (dy < 0 && n === 4 && !hasFloatUp) { release(true); return }
            else edge = dy < 0 ? 2 : 3
        }
        let position = (sideEdge ? dx : dy) * (edge % 2 ? 1 : -1)
        let v = Math.abs(sideEdge ? a[2] : a[3]) / (1000 * dt)
        distance = Math.min(1,Math.max(0,position/145))
        speed = .56*speed + .44*Math.min(1,v/1.45)
        fade = scrolling ? 0 : Math.min(1,Math.max(0,position/22))
        const enabled = Pref.allowed(prefs,edge,four,hasFloatUp)
        frames.running = fade > 0 && enabled && !Style.reduceMotion
        if (position <= 0 || !enabled) clearHint()
        else if (guided && !hintOpacity && position >= 5) {
            hintOpacity = 1
            hintHold.restart()
        }
        failsafe.restart()
    }
    function release(cancelled) {
        failsafe.stop()
        captured = null
        if (fingers === 4 && edge >= 2 && framed) Hyprland.refreshToplevels()
        fingers = 0
        ending = true
        if (cancelled || !guided || !Pref.allowed(prefs,edge,four,hasFloatUp)) clearHint()
        else if (!hintHold.running) fadeHint()
        if (cancelled) fade *= .45
        if (Style.reduceMotion || !Pref.allowed(prefs,edge,four,hasFloatUp)) fade = 0
        else if (fade > 0) frames.running = true
    }
    SocketServer {
        id: server
        path: root.socketPath
        active: root.socketPath.length > 0
        handler: Socket {
            id: peer
            parser: SplitParser {
                onRead: line => {
                    root.packet(line)
                    // End of this gesture. Close our side before Qt reports a peer error.
                    if (line.startsWith("0 ")) peer.connected = false
                }
            }
        }
    }
    Timer { id: failsafe; interval: 1300; onTriggered: root.release(false) }
    FrameAnimation {
        id: frames
        running: false
        onTriggered: {
            let dt = Math.min(.04, frameTime)
            root.phase = (root.phase + dt*(1.05+root.speed*4.8)) % 600
            root.speed *= Math.exp(-dt*6.0)
            if (root.ending) root.fade = Math.max(0, root.fade - dt*1000/Math.max(1,Style.duration(225)))
            if (root.fade <= 0) running = false
        }
    }
    PanelWindow {
        id: panel
        visible: Pref.allowed(root.prefs,root.edge,root.four,root.hasFloatUp) && (root.fade > 0 || root.hintOpacity > 0) && !!root.output
        screen: root.output
        anchors { top: true; left: true }
        readonly property int thickness: root.guided ? (root.sideEdge ? 320 : 152) : 88
        readonly property int screenW: root.output?.width ?? 1
        readonly property int screenH: root.output?.height ?? 1
        implicitWidth: root.framed ? screenW : root.sideEdge ? Math.min(screenW,thickness) : Math.min(680,Math.max(screenW*.65,Math.min(320,screenW)))
        implicitHeight: root.framed ? screenH : root.sideEdge ? Math.min(600,screenH*.65) : thickness
        margins {
            left: root.framed ? 0 : root.sideEdge ? (root.displayEdge === 0 ? 0 : panel.screenW-panel.implicitWidth) : Math.round((panel.screenW-panel.implicitWidth)/2)
            top: root.framed ? 0 : root.sideEdge ? Math.round((panel.screenH-panel.implicitHeight)/2) : (root.displayEdge === 2 ? 0 : panel.screenH-panel.implicitHeight)
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "edge-mist"
        mask: Region {}
        ActionCue {
            anchors.fill: parent
            gesture: root
        }
    }
}
