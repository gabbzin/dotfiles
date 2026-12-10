// PROTÓTIPO: cor viva da capa (a matiz saturada mais presente), não a dominante, que costuma ser preta.
import QtQuick
import qs.services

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
        const d = ctx.getImageData(0, 0, width, height).data;
        const buckets = Array.from({
            length: 24
        }, () => ({
                    weight: 0,
                    r: 0,
                    g: 0,
                    b: 0
                }));
        let grey = [0, 0, 0];
        for (let i = 0; i < d.length; i += 4) {
            const r = d[i] / 255, g = d[i + 1] / 255, b = d[i + 2] / 255;
            grey = [grey[0] + r, grey[1] + g, grey[2] + b];
            const max = Math.max(r, g, b), min = Math.min(r, g, b);
            const sat = max === 0 ? 0 : (max - min) / max;
            if (sat < 0.5 || max < 0.35)
                continue;
            const h = Qt.rgba(r, g, b, 1).hsvHue;
            const k = Math.floor(Math.max(0, h) * 24) % 24;
            const w = sat * max;
            buckets[k].weight += w;
            buckets[k].r += r * w;
            buckets[k].g += g * w;
            buckets[k].b += b * w;
        }
        let best = buckets.reduce((a, b) => b.weight > a.weight ? b : a);
        // O vermelho fica nas duas pontas da roda (345° a 15°). Ele puxa o olho: ganha se tiver
        // pelo menos metade do peso da cor mais presente (fogo laranja não apaga letreiro vermelho).
        const ends = [buckets[23], buckets[0]];
        const red = ["weight", "r", "g", "b"].reduce((o, k) => Object.assign(o, {
                    [k]: ends[0][k] + ends[1][k]
                }), {});
        if (red.weight >= best.weight * 0.5)
            best = red;
        const pixels = d.length / 4;
        // Capa sem cor viva (preto e branco): usa a média.
        root.colour = best.weight > pixels * 0.01 ? Qt.rgba(best.r / best.weight, best.g / best.weight, best.b / best.weight, 1) : Qt.rgba(grey[0] / pixels, grey[1] / pixels, grey[2] / pixels, 1);
    }
}
