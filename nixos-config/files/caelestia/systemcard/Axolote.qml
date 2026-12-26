// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// O axolote do card do sistema: mascote do NixOS 27.05, com brânquias em λ como as do floco do Nix.
//
// Os caminhos são os do desenho em docs/superpowers/specs/2026-12-26-card-do-sistema-axolote.svg.
// `mood` muda o rosto e o ritmo; `gif` (caminho) troca o desenho por um GIF, se ele carregar.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property string mood: "normal"
    // Só para o GIF.
    property bool running: true
    property string gif: ""

    readonly property bool asleep: mood === "dormindo"
    readonly property bool scared: mood === "assustado"
    readonly property bool showGif: gif !== "" && image.status === AnimatedImage.Ready

    readonly property color ink: "#1B2A4E"
    readonly property color skinTop: "#F3F8FF"
    readonly property color skinBottom: "#C9DCF4"
    readonly property color nixLight: "#7EBAE4"
    readonly property color nixDark: "#5277C3"

    // Um relógio só para tudo: `phase` conta ciclos de respiração e continua de onde estava quando o
    // humor muda, então o ritmo troca sem tranco.
    property real phase: 0
    property real time: 0
    readonly property real blink: {
        const t = (time % 5) / 5;
        return asleep || scared || t < 0.95 ? 1 : 0.08 + 0.92 * Math.abs(t - 0.975) / 0.025;
    }

    // Vai de 0 a 1 e volta, uma vez por ciclo.
    function sway(offset: real): real {
        return (1 - Math.cos((phase + offset) * 2 * Math.PI)) / 2;
    }

    // Avança a animação do desenho `dt` segundos; quem chama é o relógio do layout.
    function advance(dt: real): void {
        if (showGif)
            return;
        phase += dt / (asleep ? 6.5 : scared ? 0.55 : 3.4);
        time += dt;
    }

    implicitWidth: 272
    implicitHeight: 216

    AnimatedImage {
        id: image

        anchors.fill: parent
        source: root.gif ? `file://${root.gif}` : ""
        // Sem cache: um arquivo apagado ou trocado vale na próxima abertura.
        cache: false
        fillMode: AnimatedImage.PreserveAspectFit
        playing: root.running && root.visible
        visible: root.showGif
    }

    Item {
        id: drawing

        // Coordenadas do SVG (viewBox -16 20 272 216).
        readonly property real unit: Math.min(root.width / 272, root.height / 216)

        visible: !root.showGif
        x: (root.width - 272 * unit) / 2 + 16 * unit
        y: (root.height - 216 * unit) / 2 - 20 * unit
        scale: unit
        transformOrigin: Item.TopLeft

        Part {
            transform: Rotation {
                origin.x: 146
                origin.y: 200
                angle: -8 * root.sway(0)
            }

            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 142
                    x2: 213
                    GradientStop { position: 0; color: root.skinBottom }
                    GradientStop { position: 1; color: root.nixLight }
                }
                PathSvg { path: "M142 184C172 206 194 196 204 160C222 194 200 232 146 214Z" }
            }
        }

        // Pernas, corpo, barriga e braços.
        Part {
            Line {
                strokeColor: "#BCD2EE"
                strokeWidth: 14
                PathSvg { path: "M100 206Q94 218 84 220M140 206Q146 218 156 220" }
            }

            ShapePath {
                strokeWidth: -1
                fillGradient: SkinGradient { y1: 146; y2: 216 }
                PathSvg { path: "M86 146C78 190 92 216 120 216C148 216 162 190 154 146Z" }
            }

            ShapePath {
                strokeWidth: -1
                fillColor: "#8CFFFFFF"
                PathSvg { path: "M101 190A19 20 0 1 1 139 190A19 20 0 1 1 101 190Z" }
            }

            Line {
                strokeColor: "#D3E3F7"
                strokeWidth: 13
                PathSvg { path: "M92 166Q76 172 70 186M148 166Q164 172 170 186" }
            }
        }

        Item {
            y: 2.5 * root.sway(0)

            Gill { x: 172; y: 84; base: -42; step: 0; tint: root.nixLight }
            Gill { x: 184; y: 108; base: -8; step: 1; tint: root.nixDark }
            Gill { x: 176; y: 132; base: 26; step: 2; tint: root.nixLight; down: true }
            Gill { x: 68; y: 84; base: -42; step: 1; tint: root.nixDark; mirrored: true }
            Gill { x: 56; y: 108; base: -8; step: 2; tint: root.nixLight; mirrored: true }
            Gill { x: 64; y: 132; base: 26; step: 0; tint: root.nixDark; down: true; mirrored: true }

            // Cabeça e bochechas.
            Part {
                ShapePath {
                    strokeWidth: -1
                    fillGradient: SkinGradient { y1: 56; y2: 160 }
                    PathSvg { path: "M48 112C48 72 82 56 120 56C158 56 192 72 192 112C192 146 160 160 120 160C80 160 48 146 48 112Z" }
                }

                ShapePath {
                    strokeWidth: -1
                    fillColor: "#BFF3A6C3"
                    PathSvg { path: "M63 129A11 7 0 1 1 85 129A11 7 0 1 1 63 129ZM155 129A11 7 0 1 1 177 129A11 7 0 1 1 155 129Z" }
                }
            }

            // Olhos abertos.
            Part {
                visible: !root.asleep
                transform: Scale {
                    origin.y: 108
                    yScale: root.scared ? 1.25 : root.blink
                }

                ShapePath {
                    strokeWidth: -1
                    fillColor: root.ink
                    PathSvg { path: "M77.5 108A8.5 8.5 0 1 1 94.5 108A8.5 8.5 0 1 1 77.5 108ZM145.5 108A8.5 8.5 0 1 1 162.5 108A8.5 8.5 0 1 1 145.5 108Z" }
                }

                ShapePath {
                    strokeWidth: -1
                    fillColor: "white"
                    PathSvg { path: "M86.2 105A2.8 2.8 0 1 1 91.8 105A2.8 2.8 0 1 1 86.2 105ZM154.2 105A2.8 2.8 0 1 1 159.8 105A2.8 2.8 0 1 1 154.2 105Z" }
                }
            }

            // Olhos fechados.
            Part {
                visible: root.asleep

                Line {
                    PathSvg { path: "M77 108Q86 116 95 108M145 108Q154 116 163 108" }
                }
            }

            // Sorriso.
            Part {
                visible: !root.scared

                Line {
                    PathSvg { path: "M97 122Q120 142 143 122" }
                }
            }

            // Boca de susto.
            Part {
                visible: root.scared

                ShapePath {
                    strokeWidth: -1
                    fillColor: root.ink
                    PathSvg { path: "M112 132A8 10 0 1 1 128 132A8 10 0 1 1 112 132Z" }
                }
            }
        }
    }

    component Part: Shape {
        preferredRendererType: Shape.CurveRenderer
    }

    component Line: ShapePath {
        strokeColor: root.ink
        strokeWidth: 4
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
    }

    component SkinGradient: LinearGradient {
        GradientStop { position: 0; color: root.skinTop }
        GradientStop { position: 1; color: root.skinBottom }
    }

    // Uma brânquia: o λ do floco, com contorno claro, girando em torno da base. É feita de cápsulas
    // porque o CurveRenderer corta 1 px das pontas redondas de um traço.
    component Gill: Item {
        id: gill

        property real base
        property int step
        property color tint
        property bool down
        property bool mirrored

        transform: [
            Rotation {
                angle: gill.base + 9 * root.sway(gill.step * 0.18)
            },
            Scale {
                xScale: gill.mirrored ? -1 : 1
            }
        ]

        Lambda {
            thickness: 18
            color: "#DCEBFB"
            down: gill.down
        }

        Lambda {
            thickness: 13
            color: gill.tint
            down: gill.down
        }
    }

    component Lambda: Item {
        id: lambda

        property real thickness
        property color color
        property bool down

        // Haste: de (-8, 0) a (54, 0).
        Capsule {
            x: -8 - thickness / 2
            length: 62
            thickness: lambda.thickness
            color: lambda.color
        }

        // Ramo: de (25, 0) a (42, ±25).
        Capsule {
            x: 25 - thickness / 2
            length: 30.2
            thickness: lambda.thickness
            color: lambda.color
            turn: lambda.down ? 55.8 : -55.8
        }
    }

    // Traço de pontas redondas; gira em torno do começo.
    component Capsule: Rectangle {
        property real length
        property real thickness
        property real turn

        y: -thickness / 2
        width: length + thickness
        height: thickness
        radius: thickness / 2
        antialiasing: true
        // O centro da ponta esquerda.
        transform: Rotation {
            origin.x: thickness / 2
            origin.y: thickness / 2
            angle: turn
        }
    }
}
