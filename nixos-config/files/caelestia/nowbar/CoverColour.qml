// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/bar/ no build).
// Cor viva da capa (a regra está no pickColour do logic.js).
import QtQuick
import qs.services
import "../../services/nowbar/logic.js" as Logic

Canvas {
    id: root

    property url source
    property color colour: Colours.palette.m3primary

    width: 48
    height: 48
    opacity: 0

    onSourceChanged: if (source.toString()) loadImage(source)
    Component.onCompleted: if (source.toString()) loadImage(source)
    onImageLoaded: requestPaint()

    onPaint: {
        if (!source.toString() || !isImageLoaded(source))
            return;
        const ctx = getContext("2d");
        ctx.drawImage(source, 0, 0, width, height);
        const [r, g, b] = Logic.pickColour(ctx.getImageData(0, 0, width, height).data);
        root.colour = Qt.rgba(r, g, b, 1);
    }
}
