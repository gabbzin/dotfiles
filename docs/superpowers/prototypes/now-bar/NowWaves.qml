// PROTÓTIPO: ondas de som atravessando a barra inteira.
import QtQuick
import Caelestia.Services
import qs.services

Canvas {
    id: root

    property color colour: Colours.palette.m3primary

    onColourChanged: requestPaint()

    ServiceRef {
        service: Audio.cava
    }

    Connections {
        target: Audio.cava
        function onValuesChanged(): void {
            root.requestPaint();
        }
    }

    function wave(ctx: var, values: var, gain: real, alpha: real, color: color): void {
        const n = values.length;
        if (n < 2)
            return;
        // Espelhado: graves no meio, agudos nas pontas.
        const pts = [];
        for (let i = n - 1; i >= 0; i--)
            pts.push(values[i]);
        for (let i = 0; i < n; i++)
            pts.push(values[i]);
        const step = width / (pts.length - 1);
        const y = v => height - Math.max(0, Math.min(1, v)) * height * gain;
        ctx.beginPath();
        ctx.moveTo(0, height);
        ctx.lineTo(0, y(pts[0]));
        for (let i = 1; i < pts.length - 1; i++)
            ctx.quadraticCurveTo(i * step, y(pts[i]), (i + 0.5) * step, (y(pts[i]) + y(pts[i + 1])) / 2);
        ctx.lineTo(width, y(pts[pts.length - 1]));
        ctx.lineTo(width, height);
        ctx.closePath();
        ctx.fillStyle = Qt.rgba(color.r, color.g, color.b, alpha);
        ctx.fill();
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const values = Array.from(Audio.cava.values);
        wave(ctx, values, 0.95, 0.35, root.colour);
        wave(ctx, values.map((v, i) => values[(i + 4) % values.length]), 0.65, 0.35, Qt.lighter(root.colour, 1.35));
    }
}
