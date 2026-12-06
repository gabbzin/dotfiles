// DIVERGÊNCIA NixOS (arquivo novo, copiado para components/ no build).
// O Clawd (ou o GIF configurado) reagindo ao Claude Code: mostra o GIF do estado atual do
// ClaudeState. Usado na dock e na barra do topo, nas duas variantes; quem usa decide a altura
// (`size`) e se ele aparece ali (ClaudeState.showInDock / showInBar).
//
// Os GIFs do clawd-gifs têm todos a mesma caixa, então o Clawd não muda de tamanho entre estados.
import QtQuick
import qs.services
import qs.utils

Item {
    id: root

    // Altura do GIF; a largura segue a proporção dele.
    property real size: 48
    // Quem usa pausa a animação quando o Clawd não está à vista (ex.: dock escondida).
    property bool running: true
    // GIF mostrado (caminho com ~). A barra usa ClaudeState.barGif, que dorme sem sessão.
    property string source: ClaudeState.gif

    implicitHeight: size
    implicitWidth: gif.implicitHeight > 0 ? size * gif.implicitWidth / gif.implicitHeight : size

    AnimatedImage {
        id: gif

        anchors.fill: parent
        fillMode: AnimatedImage.PreserveAspectFit
        // Síncrono: os GIFs são pequenos, e o assíncrono deixaria um quadro vazio a cada troca de estado.
        asynchronous: false
        // Reduzir pixel art: mipmap evita o serrilhado do vizinho mais próximo.
        smooth: true
        mipmap: true
        source: root.source ? Paths.absolutePath(root.source) : ""
        playing: root.running && root.visible && status === AnimatedImage.Ready
    }
}
