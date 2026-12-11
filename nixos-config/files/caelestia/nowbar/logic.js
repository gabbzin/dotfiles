.pragma library

// Lógica da Now Bar (#73) que não depende de QML (testada com Node, ver tests/).

const LEVELS = ["soft", "medium", "strong"];
const GAINS = { soft: 1.0, medium: 1.4, strong: 1.9 };

// Cor viva da capa a partir dos pixels RGBA (0 a 255): a matiz saturada mais presente, e não a
// dominante, que em capa escura é preta. O vermelho fica nas duas pontas da roda (345° a 15°) e
// ganha se tiver pelo menos metade do peso da vencedora. Devolve [r, g, b] de 0 a 1.
function pickColour(data) {
    const buckets = [];
    for (let i = 0; i < 24; i++)
        buckets.push([0, 0, 0, 0]); // peso, r, g, b
    const sum = [0, 0, 0];
    for (let i = 0; i < data.length; i += 4) {
        const r = data[i] / 255, g = data[i + 1] / 255, b = data[i + 2] / 255;
        sum[0] += r;
        sum[1] += g;
        sum[2] += b;
        const max = Math.max(r, g, b), d = max - Math.min(r, g, b);
        const sat = max === 0 ? 0 : d / max;
        if (sat < 0.5 || max < 0.35)
            continue;
        let h = max === r ? (g - b) / d : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
        h = (h / 6 + 1) % 1;
        const bucket = buckets[Math.floor(h * 24) % 24];
        const w = sat * max;
        bucket[0] += w;
        bucket[1] += r * w;
        bucket[2] += g * w;
        bucket[3] += b * w;
    }
    let best = buckets.reduce((a, b) => b[0] > a[0] ? b : a);
    const red = buckets[23].map((v, i) => v + buckets[0][i]);
    if (red[0] >= best[0] * 0.5)
        best = red;
    const pixels = data.length / 4;
    // Capa sem cor viva (preto e branco): usa a média.
    if (best[0] <= pixels * 0.01)
        return sum.map(v => v / pixels);
    return [best[1] / best[0], best[2] / best[0], best[3] / best[0]];
}

// Nome curto da saída de áudio; Bluetooth e as demais ficam com o próprio nome.
function outputName(name) {
    if (/speaker/i.test(name))
        return "Alto-falantes";
    if (/headphone/i.test(name))
        return "Fones";
    if (/hdmi|displayport/i.test(name))
        return "HDMI";
    return name;
}

function formatTime(seconds) {
    const t = Math.max(0, Math.floor(seconds));
    return String(Math.floor(t / 60)).padStart(2, "0") + ":" + String(t % 60).padStart(2, "0");
}

// Conteúdo do ~/.local/state/caelestia/now-bar-waves: "on|off soft|medium|strong".
function parseWaves(text) {
    const parts = text.trim().split(" ");
    return {
        enabled: parts[0] !== "off",
        level: LEVELS.indexOf(parts[1]) >= 0 ? parts[1] : "strong"
    };
}

function waveGain(level) {
    return GAINS[level] ?? GAINS.strong;
}
