// PROTÓTIPO: card no estilo da Now Bar da One UI.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services
import qs.modules.bar

ClippingRectangle {
    id: root

    required property PopoutState popouts

    readonly property var player: Players.active
    readonly property bool playing: player?.isPlaying ?? false
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : 0
    readonly property color colour: swatch.colour

    // Nome curto da saída; Bluetooth e outras ficam com o próprio nome.
    function outputName(name: string): string {
        if (/speaker/i.test(name))
            return "Alto-falantes";
        if (/headphone/i.test(name))
            return "Fones";
        if (/hdmi|displayport/i.test(name))
            return "HDMI";
        return name;
    }

    function time(s: real): string {
        const t = Math.max(0, Math.floor(s));
        return String(Math.floor(t / 60)).padStart(2, "0") + ":" + String(t % 60).padStart(2, "0");
    }

    implicitWidth: 400
    implicitHeight: column.implicitHeight + 32
    radius: 40
    color: "#101010"

    Timer {
        running: root.playing
        interval: 500
        repeat: true
        triggeredOnStart: true
        onTriggered: root.player?.positionChanged()
    }

    ServiceRef {
        service: Audio.cava
    }

    CoverColour {
        id: swatch

        source: Players.getArtUrl(root.player)
    }

    // Capa de fundo, escurecida para o texto aparecer.
    Image {
        id: art

        anchors.fill: parent
        source: Players.getArtUrl(root.player)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }

    Rectangle {
        anchors.fill: parent
        color: "#99000000"
    }

    component Control: MaterialIcon {
        signal pressed

        property bool dim: false

        color: "white"
        opacity: dim ? 0.45 : 1
        fill: 1
        fontStyle: Tokens.font.icon.large

        MouseArea {
            anchors.fill: parent
            anchors.margins: -10
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.pressed()
        }
    }

    ColumnLayout {
        id: column

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 28
        anchors.rightMargin: 28
        spacing: 8

        RowLayout {
            spacing: 10

            MaterialIcon {
                text: "headphones"
                color: "white"
            }

            StyledText {
                renderType: Text.QtRendering
                Layout.fillWidth: true
                text: root.outputName(Audio.sink?.description ?? "")
                elide: Text.ElideRight
                color: "white"
            }

            // Abre o popout de áudio, para trocar a saída.
            Control {
                text: "speaker_group"
                onPressed: root.popouts.currentName = "audio"
            }
        }

        RowLayout {
            spacing: 16

            Marquee {
                Layout.fillWidth: true
                limit: 220
                scrolling: root.playing
                color: "white"
                text: [root.player?.trackTitle, root.player?.trackArtist].filter(s => s).join("  •  ")
            }

            StyledText {
                renderType: Text.QtRendering
                text: Players.getIdentity(root.player)
                color: "white"
            }
        }

        // Progresso: a parte já tocada ganha a onda por cima.
        Item {
            Layout.fillWidth: true
            implicitHeight: 34

            Rectangle {
                y: 21
                width: parent.width
                height: 7
                radius: 4
                color: "#66ffffff"
            }

            Canvas {
                id: wave

                readonly property real played: parent.width * root.progress

                width: parent.width
                height: 28
                onPlayedChanged: requestPaint()

                Connections {
                    target: Audio.cava
                    function onValuesChanged(): void {
                        wave.requestPaint();
                    }
                }

                Connections {
                    target: root
                    function onColourChanged(): void {
                        wave.requestPaint();
                    }
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    if (played < 8)
                        return;
                    const v = Array.from(Audio.cava.values).slice(0, 12);
                    const top = 21, bottom = 28, r = 3.5;
                    const step = played / (v.length + 1);
                    // Sobe da borda de cima do trilho; nas pontas encosta nele.
                    const y = i => i < 0 || i >= v.length ? top : top - Math.min(1, v[i]) * 20;
                    ctx.beginPath();
                    ctx.moveTo(0, bottom - r);
                    ctx.quadraticCurveTo(0, top, r, top);
                    for (let i = 0; i < v.length; i++)
                        ctx.quadraticCurveTo((i + 1) * step, y(i), (i + 1.5) * step, (y(i) + y(i + 1)) / 2);
                    ctx.lineTo(played, top);
                    ctx.lineTo(played, bottom);
                    ctx.lineTo(r, bottom);
                    ctx.quadraticCurveTo(0, bottom, 0, bottom - r);
                    ctx.closePath();
                    ctx.fillStyle = root.colour;
                    ctx.fill();
                }
            }

            Rectangle {
                x: parent.width * root.progress - width / 2
                y: 24.5 - height / 2
                width: 20
                height: 20
                radius: 10
                color: root.colour
                border.color: "white"
                border.width: 3
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.player?.canSeek ?? false
                cursorShape: Qt.PointingHandCursor
                onClicked: e => root.player.position = Math.max(0, Math.min(1, e.x / width)) * root.player.length
            }
        }

        RowLayout {
            StyledText {
                renderType: Text.QtRendering
                Layout.fillWidth: true
                text: root.time(root.player?.position ?? 0)
                color: "#ccffffff"
            }

            StyledText {
                renderType: Text.QtRendering
                text: root.time(root.player?.length ?? 0)
                color: "#ccffffff"
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 44

            Control {
                text: "shuffle"
                dim: !(root.player?.shuffle ?? false)
                onPressed: if (root.player?.shuffleSupported) root.player.shuffle = !root.player.shuffle
            }
            Control {
                text: "skip_previous"
                onPressed: root.player?.previous()
            }
            Control {
                text: root.playing ? "pause" : "play_arrow"
                onPressed: root.player?.togglePlaying()
            }
            Control {
                text: "skip_next"
                onPressed: root.player?.next()
            }
            Control {
                text: root.player?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
                dim: (root.player?.loopState ?? MprisLoopState.None) === MprisLoopState.None
                onPressed: {
                    if (root.player?.loopSupported)
                        root.player.loopState = root.player.loopState === MprisLoopState.None ? MprisLoopState.Playlist : root.player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None;
                }
            }
        }
    }
}
