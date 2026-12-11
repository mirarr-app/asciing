#version 300 es
precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
uniform float time;
out vec4 fragColor;

// Exact base wallpaper color #0c120d -> RGB(12, 18, 13)
const vec3 MEADOW_BG = vec3(12.0 / 255.0, 18.0 / 255.0, 13.0 / 255.0);
const float PI = 3.14159265359;

// Ported from living-ascii (src/ascii.js & src/font5x7.js):
// 5x7 cell grid with last column and bottom row left blank for crisp letter spacing.
const vec2 CELL = vec2(5.0, 7.0);

float luma(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// --- Smooth 2D Noise & fBm for wind waves, terrain hills, and cloud light pools ---
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise2D(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 m = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        v += a * noise2D(p);
        p = m * p * 2.02 + vec2(19.3, 27.1);
        a *= 0.5;
    }
    return v;
}

// --- Fallback 5x7 bitmap ramp from living-ascii/src/font5x7.js: " .:-+=o*#@" ---
// (x in 0..4, y in 0..6 top-down; col 4 and row 6 blank)
float rampGlyph(int idx, ivec2 p, out float cover) {
    cover = 0.02;
    if (p.x < 0 || p.x > 3 || p.y < 0 || p.y > 5) return 0.0;
    int row = 0;
    if (idx <= 0) {
        cover = 0.02;
        return 0.0;
    } else if (idx == 1) { // '.'
        cover = 1.0 / 35.0;
        if (p.y == 5) row = 4;
    } else if (idx == 2) { // ':'
        cover = 2.0 / 35.0;
        if (p.y == 2 || p.y == 5) row = 4;
    } else if (idx == 3) { // '-'
        cover = 3.0 / 35.0;
        if (p.y == 3) row = 14;
    } else if (idx == 4) { // '+'
        cover = 5.0 / 35.0;
        if (p.y == 2 || p.y == 4) row = 4;
        else if (p.y == 3) row = 14;
    } else if (idx == 5) { // '='
        cover = 6.0 / 35.0;
        if (p.y == 2 || p.y == 4) row = 14;
    } else if (idx == 6) { // 'o'
        cover = 8.0 / 35.0;
        if (p.y == 2 || p.y == 4) row = 6;
        else if (p.y == 3) row = 9;
    } else if (idx == 7) { // '*'
        cover = 9.0 / 35.0;
        if (p.y == 1 || p.y == 5) row = 21;
        else if (p.y == 2 || p.y == 4) row = 14;
        else if (p.y == 3) row = 31;
    } else if (idx == 8) { // '#'
        cover = 14.0 / 35.0;
        if (p.y == 1 || p.y == 3 || p.y == 5) row = 10;
        else if (p.y == 2 || p.y == 4) row = 31;
    } else { // '@'
        cover = 15.0 / 35.0;
        if (p.y == 0) row = 6;
        else if (p.y == 1) row = 9;
        else if (p.y == 2) row = 11;
        else if (p.y == 3) row = 11;
        else if (p.y == 4) row = 8;
        else if (p.y == 5) row = 7;
    }
    return float((row >> (4 - p.x)) & 1);
}

// --- Directional 8-angle x 4-weight rotating stroke glyph (ported from living-ascii/src/ascii.js) ---
// Evaluates a crisp oriented stroke inside the 4x6 inner box of the 5x7 cell.
float strokeGlyph(float theta, int weight, vec2 cellLocalPx, out float cover) {
    // Keep last column (x >= 4) and bottom row (y >= 6) blank so neighbours don't merge
    if (cellLocalPx.x >= 4.0 || cellLocalPx.y >= 6.0) {
        cover = 0.25;
        return 0.0;
    }

    // Quantize to 8 discrete angles (0..7 * PI/8), matching BINS = 8 in living-ascii
    float bin = mod(floor(mod(theta, PI) / (PI / 8.0) + 0.5), 8.0);
    float qTheta = bin * (PI / 8.0);

    // Weight parameters [halfLen, halfThick, approx coverage fraction]
    float halfLen = 1.5;
    float halfThick = 0.42;
    cover = 3.0 / 35.0;
    if (weight == 1) {
        halfLen = 2.6;
        halfThick = 0.48;
        cover = 6.0 / 35.0;
    } else if (weight == 2) {
        halfLen = 3.1;
        halfThick = 0.72;
        cover = 10.0 / 35.0;
    } else if (weight >= 3) {
        halfLen = 3.3;
        halfThick = 1.05;
        cover = 14.0 / 35.0;
    }

    // Center inside the 4x6 box
    vec2 p = (floor(cellLocalPx) + 0.5) - vec2(2.0, 3.0);
    vec2 d = vec2(cos(qTheta), sin(qTheta));
    float along = abs(dot(p, d));
    float across = abs(-p.x * d.y + p.y * d.x);

    return (across <= halfThick && along <= halfLen) ? 1.0 : 0.0;
}

// --- Living-ASCII Wind Field & Sunlit Meadow Colour ---
// Computes the local wind heading, directional coherence, sunlit gust intensity, and meadow colour.
void evaluateWindField(vec2 uv, out vec3 baseCol, out float theta, out float coh, out float gust) {
    // Travelling wind waves sweeping diagonally across the field (like a school of fish)
    vec2 windDir = normalize(vec2(0.85, -0.35));
    float wavePhase1 = dot(uv * vec2(7.5, 4.5), windDir) - time * 0.65;
    float wavePhase2 = dot(uv * vec2(14.0, 9.0), vec2(-0.4, 0.9)) - time * 0.42;

    float f1 = fbm(uv * vec2(4.2, 3.2) - windDir * time * 0.14);
    float f2 = fbm(uv * vec2(9.5, 7.5) + vec2(f1 * 1.4) - windDir * time * 0.24);

    // Wind heading turns smoothly as gusts roll through
    float baseAngle = 0.35 + 0.45 * sin(wavePhase1 + f1 * 3.8) + 0.28 * cos(wavePhase2 + f2 * 2.6);
    // Subtle global slow lean
    theta = baseAngle + 0.18 * sin(time * 0.18);

    // Directional coherence (strongest in sweeping gusts, softer in calm pockets)
    coh = clamp(0.25 + 0.75 * smoothstep(0.28, 0.72, f2 + 0.25 * sin(wavePhase1)), 0.0, 1.0);

    // Drifting sunlight pools through cloud gaps (living-ascii lighting pass)
    float cloudPool = fbm(uv * vec2(2.8, 2.2) - vec2(time * 0.06, -time * 0.03));
    float sunFlash = pow(max(0.0, sin(wavePhase1 * 0.8 + f1 * 2.5)), 2.2);
    gust = clamp(smoothstep(0.36, 0.76, cloudPool) * 0.72 + sunFlash * 0.45, 0.0, 1.0);

    // Natural twilight-to-sunlit meadow hues (olive, moss, sage, warm sunlit wheat tips)
    vec3 deepShadow = vec3(0.06, 0.10, 0.06);
    vec3 mossMid    = vec3(0.17, 0.30, 0.14);
    vec3 sageBright = vec3(0.42, 0.56, 0.24);
    vec3 sunlitTip  = vec3(0.76, 0.74, 0.38);

    vec3 c = mix(deepShadow, mossMid, smoothstep(0.15, 0.58, f1));
    c = mix(c, sageBright, smoothstep(0.30, 0.78, f2 * 0.65 + gust * 0.55));
    c = mix(c, sunlitTip, smoothstep(0.55, 0.96, gust * (0.5 + 0.5 * f2)) * 0.65);

    baseCol = c;
}

// --- Per-Cell Colour Solve ported directly from living-ascii/src/ascii.js ---
vec3 solveAsciiCellColor(vec3 c, float glyphMask, float f) {
    float l = luma(c);
    float target = l * (0.84 + 0.16 * smoothstep(0.15, 0.7, l));
    float mx = max(c.r, max(c.g, c.b));
    vec3 hue = c / max(mx, 1e-4);

    // Boost strokes more in shadow so they read cleanly, gently in highlights
    float boost = mix(2.0, 1.3, smoothstep(0.2, 0.7, l));
    float gv = min(min(1.0, mx * boost), target / max(f * max(luma(hue), 1e-4), 1e-4));
    vec3 ink = hue * gv;

    // Warm cream shoulder near full brightness (avoids harsh neon)
    float shoulder = smoothstep(0.75, 1.0, gv);
    ink = mix(ink, vec3(luma(ink)) * vec3(1.04, 1.0, 0.82), 0.35 * shoulder);

    float lg = luma(ink);
    float b = (f < 0.999) ? clamp((target - f * lg) / ((1.0 - f) * max(l, 1e-4)), 0.0, 1.0 / max(mx, 1e-4)) : 0.0;

    return (glyphMask > 0.5) ? ink : c * b;
}

void main() {
    vec2 uv = v_texcoord;
    vec2 res = vec2(textureSize(tex, 0));

    vec4 origSample = texture(tex, uv);
    vec3 orig = origSample.rgb;

    // Separate bare wallpaper canvas from windows
    float bgDist = length(orig - MEADOW_BG);
    float isWindow = smoothstep(0.008, 0.022, bgDist);

    // 5x7 living-ascii cell coordinates
    vec2 fragPx = uv * res;
    vec2 cellIdx = floor(fragPx / CELL);
    vec2 cellCenterUV = (cellIdx + 0.5) * CELL / res;
    vec2 cellLocalPx = fract(fragPx / CELL) * CELL;

    // Evaluate wind field at cell center
    vec3 meadowCol;
    float theta, coh, gust;
    evaluateWindField(cellCenterUV, meadowCol, theta, coh, gust);

    float l = luma(meadowCol);
    float v = smoothstep(0.0, 0.75, l);

    // Pick directional stroke glyph when wind coherence is strong, else density ramp
    float glyphMask = 0.0;
    float cover = 0.15;
    if (coh > 0.32 && v > 0.04) {
        int weight = (v < 0.14) ? 0 : (v < 0.36) ? 1 : (v < 0.62) ? 2 : 3;
        glyphMask = strokeGlyph(theta, weight, cellLocalPx, cover);
    } else {
        int rIdx = int(clamp(floor(pow(v, 1.25) * 10.0), 0.0, 9.0));
        glyphMask = rampGlyph(rIdx, ivec2(floor(cellLocalPx)), cover);
    }

    // --- 1. Bare Wallpaper Path: Full Living-ASCII Wind-Swept Meadow ---
    vec3 meadowResult = solveAsciiCellColor(meadowCol, glyphMask, cover);
    // Subtle organic vignette (matching living-ascii)
    vec2 vg = (uv - 0.5) * vec2(1.15, 0.85);
    meadowResult *= 1.0 - 0.22 * pow(clamp(dot(vg, vg) * 2.4, 0.0, 1.0), 1.6);

    // --- 2. Window Path: Subtle Rotating Wind-Stroke ASCII on Sunlit Gusts ---
    float origLum = luma(orig);
    float textProtect = 1.0 - smoothstep(0.28, 0.72, origLum) * 0.74;

    // Only let the stronger rolling sunlit gusts shimmer softly across windows
    float winGust = smoothstep(0.32, 0.85, gust);
    vec3 gustTint = mix(vec3(0.45, 0.66, 0.32), vec3(0.84, 0.82, 0.52), winGust);
    vec3 winResult = orig + gustTint * winGust * 0.018 * textProtect;
    winResult = mix(winResult, max(winResult, gustTint * (0.42 + 0.38 * winGust)), glyphMask * winGust * 0.34 * textProtect);

    vec3 finalCol = mix(meadowResult, winResult, isWindow);
    fragColor = vec4(clamp(finalCol, 0.0, 1.0), origSample.a);
}
