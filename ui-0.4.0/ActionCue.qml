import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Preferences.js" as Pref

Item {
    id: cue
    required property var gesture
    readonly property var g: gesture
    readonly property var box: g.framed ? g.origin : null
    readonly property bool zoom: !!box && g.edge === 3
    readonly property bool lift: !!box && g.edge === 2
    // A small lift or settling motion, without predicting a new layout.
    readonly property real liftInset: lift ? progress * Math.min(16,box.w*.05,box.h*.05) : 0
    readonly property real liftY: lift ? (box.floating ? Math.min(height-box.y-box.h,12*progress) : -Math.min(box.y,18*progress)) : 0
    readonly property bool minimal: g.prefs.feedback === 3
    readonly property real progress: Style.reduceMotion ? 0 : g.distance
    readonly property real level: g.fade * Math.min(1,g.prefs.strength/85)
    readonly property var weights: Pref.emphasis(box,width,height,zoom,g.displayEdge)
    readonly property int side: zoom && !box.full && weights[g.displayEdge] < .8
        ? weights.indexOf(1) : g.displayEdge
    readonly property bool vertical: side < 2
    readonly property var stops: Pref.swatches(g.prefs.colors,g.colors,g.four)
    readonly property int destination: Pref.destination(g.workspace,g.edge,g.reversed)
    Translations { id: tr; directory: Qt.resolvedUrl("../i18n") }

    // Hyprland interpolates fullscreen over 250 units of motion. On exit,
    // suggest the contraction without inventing a destination tile.
    readonly property real k: zoom && !box.full && !Style.reduceMotion ? Math.min(1,Math.max(0,g.dy/250)) : 0
    readonly property real inset: zoom && box.full ? progress * Math.min(46,width*.08,height*.08) : 0
    Item {
        id: frame
        readonly property real pad: cue.lift && !cue.box.floating ? cue.liftInset : 0
        x: cue.lift ? cue.box.x+pad : cue.box ? cue.box.x*(1-cue.k)+cue.inset : 0
        y: cue.lift ? cue.box.y+pad+cue.liftY : cue.box ? cue.box.y*(1-cue.k)+cue.inset : 0
        width: cue.lift ? cue.box.w-2*pad : cue.box ? cue.box.w*(1-cue.k)+cue.width*cue.k-2*cue.inset : cue.width
        height: cue.lift ? cue.box.h-2*pad : cue.box ? cue.box.h*(1-cue.k)+cue.height*cue.k-2*cue.inset : cue.height
        Item {
            anchors.fill: parent
            visible: !!cue.box
            opacity: cue.level
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 4
                color: "transparent"
                border.width: 2
                border.color: cue.stops[0]
                opacity: .38 + .24*cue.progress
            }
            // A narrow wash runs along every side. The highlight spreads from
            // the midpoint, in proportion to how far this edge will move.
            Repeater {
                model: 4
                Item {
                    id: band
                    required property int index
                    readonly property real weight: cue.weights[index]
                    readonly property color ink: cue.stops[index % cue.stops.length]
                    readonly property real energy: Math.min(1,.17 + .47*cue.progress + .36*cue.g.speed)
                    width: Math.max(0,(index < 2 ? frame.height : frame.width)-6)
                    height: Math.min(frame.width*.2, frame.height*.2, 4+(6+weight*22)*energy)
                    rotation: [-90,90,0,180][index]
                    x: (frame.width-width)/2 + (index === 0 ? -1 : index === 1 ? 1 : 0)*(frame.width-height-2)/2
                    y: (frame.height-height)/2 + (index === 2 ? -1 : index === 3 ? 1 : 0)*(frame.height-height-2)/2
                    Rectangle {
                        anchors.fill: parent
                        visible: !cue.minimal
                        opacity: (.08+.39*band.weight)*band.energy
                        gradient: Gradient {
                            GradientStop { position: 0; color: band.ink }
                            GradientStop { position: .35; color: Qt.alpha(band.ink,.4) }
                            GradientStop { position: 1; color: Qt.alpha(band.ink,0) }
                        }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width * (.08+.91*cue.progress) * (.52+.48*band.weight)
                        height: 1 + Math.round(3*band.weight*band.energy)
                        radius: height/2
                        color: band.ink
                        opacity: .28+.72*band.weight
                    }
                }
            }
        }
        Mist {
            id: strip
            visible: !cue.g.scrolling && !cue.minimal
            width: Math.min(frame.width, cue.vertical ? 88 : 680)
            height: Math.min(frame.height, cue.vertical ? 600 : 88)
            x: cue.side === 0 ? 0 : cue.side === 1 ? frame.width-width : (frame.width-width)/2
            y: cue.side === 2 ? 0 : cue.side === 3 ? frame.height-height : (frame.height-height)/2
            prefs: cue.g.prefs
            colors: cue.g.colors
            four: cue.g.four
            side: cue.side
            distanceGain: cue.g.distance
            velocityGain: cue.g.speed
            phase: cue.g.phase
            fade: cue.g.fade
        }
        Rectangle {
            visible: !cue.g.scrolling && cue.minimal && !cue.box
            readonly property real reach: .18 + cue.progress*.57
            width: cue.vertical ? 4 : frame.width*reach
            height: cue.vertical ? frame.height*reach : 4
            x: cue.side === 0 ? 0 : cue.side === 1 ? frame.width-width : (frame.width-width)/2
            y: cue.side === 2 ? 0 : cue.side === 3 ? frame.height-height : (frame.height-height)/2
            radius: 2
            color: cue.stops[0]
            opacity: cue.level
        }
        Rectangle {
            id: chip
            visible: cue.g.guided && cue.g.hintOpacity > 0 && caption.text.length > 0
            opacity: cue.g.hintOpacity
            width: Math.min(Math.max(0,cue.width-12),caption.implicitWidth+Style.space(26))
            height: caption.implicitHeight+Style.space(14)
            radius: Math.min(Style.space(9),height/2)
            color: Qt.alpha(Commons.Color.popups.background,.96)
            border.color: cue.stops[0]
            border.width: 1
            x: Pref.hintOffset(frame.x,frame.width,width,cue.width,
                cue.side === 0 ? -1 : cue.side === 1 ? 1 : 0, 86)
            y: Pref.hintOffset(frame.y,frame.height,height,cue.height,
                cue.side === 2 ? -1 : cue.side === 3 ? 1 : 0, 86)
            Text {
                id: caption
                anchors.centerIn: parent
                font.family: Style.font.family
                width: Math.max(0,chip.width-Style.space(26))
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.pixelSize: Style.font.body + 1
                font.bold: true
                textFormat: Text.PlainText
                color: Commons.Color.popups.text
                text: {
                    if (!cue.g.guided) return ""
                    const key = Pref.hintKey(cue.g.four,cue.g.edge,cue.destination,cue.box,cue.g.consoleOpen)
                    if (!key) return ""
                    return cue.destination ? tr.t(key).arg(Commons.I18n.formatNumber(cue.destination)) : tr.t(key)
                }
            }
        }
    }
}
