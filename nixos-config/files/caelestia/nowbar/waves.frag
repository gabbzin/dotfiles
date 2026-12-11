#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float gain; // tamanho escolhido no Control Center
    float quietLeft;  // até onde vai o texto da esquerda (fração da largura)
    float quietRight; // onde começam os ícones e o relógio
    float fadeWidth;
    vec4 colour;
    mat4 low;   // bandas 0..15
    mat4 high;  // bandas 16..31
};

float band(int i) {
    i = clamp(i, 0, 31);
    int j = i % 16;
    // Qt.matrix4x4 preenche por linha; no GLSL o índice é [coluna][linha].
    return i < 16 ? low[j % 4][j / 4] : high[j % 4][j / 4];
}

// Curva suave (Catmull-Rom) passando pelas bandas.
float level(float x) {
    int i = int(floor(x));
    float t = fract(x);
    float a = band(i - 1), b = band(i), c = band(i + 1), d = band(i + 2);
    return clamp(0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t), 0.0, 1.0);
}

vec4 layer(vec3 rgb, float height, float fromBottom) {
    float px = fwidth(fromBottom);
    float fill = 1.0 - smoothstep(height - px, height + px, fromBottom);
    // Mais forte perto da crista, esmaecendo para baixo.
    float body = fill * mix(0.12, 0.42, clamp(fromBottom / max(height, 0.001), 0.0, 1.0));
    float glow = exp(-abs(fromBottom - height) / (px * 2.5)) * step(0.02, height) * 0.55;
    float alpha = clamp(body + glow, 0.0, 1.0);
    return vec4(rgb * alpha, alpha); // alfa pré-multiplicado
}

void main() {
    // Espelhado: graves no meio, agudos nas pontas.
    float x = abs(qt_TexCoord0.x - 0.5) * 2.0 * 31.0;
    float fromBottom = 1.0 - qt_TexCoord0.y;

    vec4 back = layer(colour.rgb, min(level(x) * 0.95 * gain, 0.96), fromBottom);
    vec4 front = layer(mix(colour.rgb, vec3(1.0), 0.3), min(level(mod(x + 4.0, 31.0)) * 0.65 * gain, 0.96), fromBottom);
    // Atrás de texto e ícones as ondas quase somem, para não borrar a leitura.
    float u = qt_TexCoord0.x;
    float quiet = smoothstep(quietLeft - fadeWidth, quietLeft + fadeWidth, u) * (1.0 - smoothstep(quietRight - fadeWidth, quietRight + fadeWidth, u));
    fragColor = (front + back * (1.0 - front.a)) * mix(0.08, 1.0, quiet) * qt_Opacity;
}
