import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Preferences.js" as Pref

BarWidget {
    id: root
    moduleName: "io.github.nicholasnadel.edge-mist"
    readonly property var controller: bar && bar.shell && typeof bar.shell.serviceFor === "function"
        ? bar.shell.serviceFor(moduleName) : null
    readonly property var prefs: controller ? controller.prefs : Pref.defaults()
    readonly property var themeColors: controller?.colors || ({accent:root.accent,cyan:Commons.Color.cyan,magenta:Commons.Color.magenta})
    property bool popupOpen: false
    property bool previewFour: false
    property bool confirming: false
    property string confirmUp: ""
    onPopupOpenChanged: if (!popupOpen) {
        confirming = false
        confirmUp = ""
    }
    property real playhead: 1.4
    readonly property color ink: Commons.Color.popups.text
    readonly property color accent: Commons.Color.accent
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight

    function close() { popupOpen = false }
    function open() { popupOpen = true }
    ShellIpc {
        target: "io.github.nicholasnadel.edge-mist.widget"
        function toggle(): void { root.popupOpen = !root.popupOpen }
    }
    function change(key,v) { if (controller) controller.change(key,v) }
    Translations { id: tr; directory: Qt.resolvedUrl("../i18n") }
    Translations { id: motion; directory: Qt.resolvedUrl("../carry/i18n") }
    WidgetButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        text: "󰞍"
        dimmed: !root.prefs.active
        tooltipText: tr.t("tooltip")
        onPressed: mouseButton => {
            if (mouseButton === Qt.RightButton) root.change("active",!root.prefs.active)
            else root.popupOpen = !root.popupOpen
        }
    }
    component Label: Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        color: root.ink
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    component Pick: Button {
        fontSize: Style.font.caption
        horizontalPadding: Style.space(5)
        verticalPadding: Style.space(4)
        focusable: true
        bordered: true
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: Style.space(30)
    }
    component Choices: RowLayout {
        id: choices
        required property var options
        required property string field
        property string title: ""
        Layout.fillWidth: true
        spacing: Style.space(5)
        Label {
            visible: choices.title !== ""
            text: choices.title
            Layout.preferredWidth: Style.space(110)
        }
        Repeater {
            model: choices.options
            Pick {
                required property string modelData
                required property int index
                text: tr.t(modelData)
                selected: root.prefs[choices.field] === index
                onClicked: root.change(choices.field,index)
            }
        }
    }
    component Divider: Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: Style.space(3)
        Layout.bottomMargin: Style.space(3)
        implicitHeight: 1
        color: Qt.alpha(root.ink,.17)
    }
    FrameAnimation {
        running: root.popupOpen && !Style.reduceMotion
        onTriggered: root.playhead = (root.playhead+Math.min(frameTime,.05)*1.6)%600
    }

    PopupCard {
        id: popup
        anchorItem: button
        bar: root.bar
        owner: root
        open: root.popupOpen
        contentWidth: popup.fittedContentWidth(Style.space(420))
        contentHeight: popup.fittedContentHeight(body.implicitHeight)
        Flickable {
            anchors.fill: parent
            clip: true
            contentHeight: body.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            ColumnLayout {
                id: body
                width: parent.width
                spacing: Style.space(9)
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: tr.t("title")
                        font.bold: true
                        font.pixelSize: Style.font.subtitle
                        Layout.fillWidth: true
                    }
                    Label {
                        font.pixelSize: Style.font.caption
                        opacity: .7
                        text: root.controller?.health === "ready" ? tr.t(root.prefs.active?"ready":"paused") : ""
                    }
                    ToggleSwitch {
                        checked: root.prefs.active
                        onToggled: root.change("active",!checked)
                    }
                }
                RowLayout {
                    visible: !!root.controller && root.controller.health !== "ready"
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font.pixelSize: Style.font.caption
                        text: tr.t(root.controller?.health || "starting")
                    }
                    Button {
                        visible: root.controller?.health === "missing" || root.controller?.health === "error"
                        text: tr.t(root.controller?.health === "missing" ? "setup" : "retry")
                        bordered: true
                        onClicked: root.controller.connectBridge(true)
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Style.space(96)
                    color: Qt.alpha(root.ink,.055)
                    clip: true
                    Mist {
                        anchors.fill: parent
                        prefs: root.prefs
                        colors: root.themeColors
                        four: root.previewFour
                        intensity: strength.liveValue/85
                        phase: root.playhead
                        distanceGain: .83 + .16*Math.sin(root.playhead*1.6)
                        velocityGain: .60 + .30*Math.sin(root.playhead*1.6+.95)
                    }
                    RowLayout {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: Style.space(9)
                        Label {
                            text: tr.t("preview").toUpperCase()
                            font.letterSpacing: 1.2
                            font.pixelSize: Style.font.caption
                            Layout.fillWidth: true
                            opacity: .75
                        }
                        Repeater {
                            model: ["three","four"]
                            Pick {
                                required property int index
                                required property string modelData
                                Layout.fillWidth: false
                                Layout.preferredWidth: Style.space(90)
                                Layout.preferredHeight: Style.space(25)
                                text: tr.t(modelData)
                                selected: root.previewFour === (index===1)
                                onClicked: root.previewFour = index===1
                            }
                        }
                    }
                }
                Choices { options: ["mist","cloud","dither","grid"]; field: "style" }
                Label { text: tr.t("palette"); font.bold: true }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    rowSpacing: Style.space(5)
                    columnSpacing: Style.space(5)
                    Repeater {
                        model: Pref.palettes
                        Pick {
                            id: swatch
                            required property string modelData
                            required property int index
                            text: tr.t(modelData)
                            selected: root.prefs.colors === index
                            onClicked: root.change("colors", index)
                            Layout.preferredHeight: Style.space(37)
                            bottomPadding: Style.space(11)
                            RowLayout {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: Style.space(5)
                                height: Style.space(4)
                                spacing: 0
                                Repeater {
                                    model: Pref.swatches(swatch.index, root.themeColors, root.previewFour)
                                    Rectangle {
                                        required property var modelData
                                        color: modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                    }
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    Label { text: tr.t("strength"); Layout.preferredWidth: Style.space(110) }
                    PanelSlider {
                        id: strength
                        Layout.fillWidth: true
                        minimum: 10; maximum: 100; step: 5; integer: true
                        value: root.prefs.strength
                        fillColor: root.accent
                        trackColor: Qt.alpha(root.ink,.16)
                        onReleased: v => root.change("strength",Math.round(v))
                    }
                    Label { text: Commons.I18n.formatNumber(strength.liveValue)+"%"; font.pixelSize: Style.font.caption }
                }
                Divider {}
                Label { text: tr.t("feedback"); font.bold: true }
                Choices { options: ["classic","subtle","guided","minimal"]; field: "feedback" }
                Label {
                    Layout.fillWidth: true
                    font.pixelSize: Style.font.caption
                    opacity: .8
                    wrapMode: Text.Wrap
                    text: tr.t(root.prefs.four ? ["edgesHint","subtleHint","guidedHint","minimalHint"][root.prefs.feedback ?? 2] : "fourOff")
                }
                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: Style.space(2)
                        Layout.fillWidth: true
                        Label { text: motion.t("scroll"); font.bold: true }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            font.pixelSize: Style.font.caption
                            opacity: .8
                            text: motion.t(root.controller?.scrollBusy ? "working"
                                : root.controller?.scrollActive ? "running"
                                : root.controller?.scrollFailed ? "failed"
                                : !root.controller?.canScroll ? "needsSetup" : "trial")
                        }
                    }
                    ToggleSwitch {
                        enabled: !!root.controller?.canScroll
                        busy: root.controller?.scrollBusy ?? false
                        checked: root.controller?.scrollActive ?? false
                        onToggled: root.controller.setScroll(!checked)
                    }
                }
                Label { text: tr.t("edges"); font.bold: true }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Style.space(5)
                    LayoutMirroring.enabled: false
                    Repeater {
                        model: ["left","right","top","bottom"]
                        Pick {
                            required property string modelData
                            required property int index
                            text: tr.t(modelData)
                            selected: !!(root.prefs.edges & (1<<index))
                            onClicked: root.change("edges",root.prefs.edges ^ (1<<index))
                        }
                    }
                }
                Choices { title: tr.t("horizontal"); options: ["same","opposite"]; field: "horizontal" }
                Choices { title: tr.t("vertical"); options: ["same","opposite"]; field: "vertical" }
                Divider {}
                RowLayout {
                    ColumnLayout {
                        spacing: Style.space(2)
                        Layout.fillWidth: true
                        Label { text: tr.t("natural"); font.bold: true }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            font.pixelSize: Style.font.caption
                            opacity: .78
                            text: tr.t(root.controller?.hasBindings ? (root.prefs.natural ? "forward" : "back")
                                : root.controller?.installing ? "installing"
                                : root.confirming ? "confirm"
                                : root.controller?.bindingFailed ? "conflict" : "bindings")
                        }
                    }
                    ToggleSwitch {
                        visible: !!root.controller?.hasBindings
                        checked: root.prefs.natural
                        onToggled: root.change("natural",!checked)
                    }
                    Button {
                        visible: !!root.controller && !root.controller.hasBindings && !root.controller.installing
                        bordered: true
                        text: tr.t(root.confirming ? "install" : "setupSwipes")
                        onClicked: {
                            root.confirmUp = ""
                            if (root.confirming) root.controller.installBindings()
                            root.confirming = !root.confirming
                        }
                    }
                }
                RowLayout {
                    ColumnLayout {
                        spacing: Style.space(2)
                        Layout.fillWidth: true
                        Label { text: tr.t("upGesture"); font.bold: true }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            font.pixelSize: Style.font.caption
                            opacity: .78
                            text: tr.t(root.confirmUp === "remove" ? "confirmUpRemove"
                                : root.confirmUp === "add" ? "confirmUpAdd"
                                : root.controller?.floatFailed ? "conflict"
                                : root.controller?.hasFloatUp ? "upEnabled" : "upDisabled")
                        }
                    }
                    Button {
                        bordered: true
                        enabled: !!root.controller && !root.controller.installing
                        text: tr.t(root.confirmUp ? "confirmChange" : root.controller?.hasFloatUp ? "disableUp" : "enableUp")
                        onClicked: {
                            root.confirming = false
                            const action = root.controller.hasFloatUp ? "remove" : "add"
                            if (root.confirmUp === action) {
                                root.confirmUp = ""
                                root.controller.configureBindings(true,action === "remove")
                            } else root.confirmUp = action
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: tr.t("effects"); font.pixelSize: Style.font.caption }
                    Repeater {
                        model: ["three","four"]
                        Pick {
                            required property string modelData
                            text: tr.t(modelData)
                            selected: root.prefs[modelData]
                            onClicked: root.change(modelData,!selected)
                        }
                    }
                    Pick { text: tr.t("reset"); onClicked: if(root.controller) root.controller.save(Pref.defaults()) }
                }
                Label { visible: !!root.controller?.saveFailed; text: tr.t("failed") }
            }
        }
    }
}
