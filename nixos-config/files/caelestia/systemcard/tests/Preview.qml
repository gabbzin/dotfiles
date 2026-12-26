// Bancada visual do card do sistema: vira o shell.qml de uma cópia do shell (ver preview.sh).
// Desenha um componente numa janela atrás de tudo, salva como PNG e sai.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia
import qs.components.containers
// Sem uso direto: é o que faz o Quickshell registrar os tipos da pasta.
import qs.modules.systemcard

ShellRoot {
    id: root

    settings.watchFiles: false

    // A fonte do shell, como no shell.qml.
    FontLoader {
        source: Quickshell.shellPath("assets/google-sans-flex/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf")
    }

    StyledWindow {
        name: "systemcard-preview"
        screen: Quickshell.screens[0]

        WlrLayershell.layer: WlrLayer.Background
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        implicitWidth: frame.width
        implicitHeight: frame.height

        Rectangle {
            id: frame

            property Item item

            width: (item?.width ?? 1) + 32
            height: (item?.height ?? 1) + 32
            color: Quickshell.env("PREVIEW_BG")

            Component.onCompleted: {
                const c = Qt.createComponent(Quickshell.shellPath(`modules/systemcard/${Quickshell.env("PREVIEW_COMPONENT")}.qml`));
                if (c.status !== Component.Ready) {
                    console.error("PREVIEW", c.errorString());
                    Qt.exit(1);
                    return;
                }
                item = c.createObject(frame, Object.assign({ x: 16, y: 16 }, JSON.parse(Quickshell.env("PREVIEW_PROPS"))));
            }
        }
    }

    Timer {
        running: true
        interval: parseInt(Quickshell.env("PREVIEW_DELAY"))
        onTriggered: CUtils.saveItem(frame, `file://${Quickshell.env("PREVIEW_OUT")}`, () => Qt.exit(0), () => Qt.exit(1))
    }
}
