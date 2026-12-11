#version 300 es
precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
uniform float time;
out vec4 fragColor;

// Exact obsidian-olive wallpaper backdrop #0b0e0b -> RGB(11, 14, 11)
const vec3 FLAME_BG = vec3(11.0 / 255.0, 14.0 / 255.0, 11.0 / 255.0);

float luma(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// --- Smooth 2D Noise & Domain-Warped fBm for Curling Turbulent Flames ---
float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.5);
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
    mat2 rot = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        v += a * noise2D(p);
        p = rot * p * 2.04 + vec2(13.7, 29.3);
        a *= 0.5;
    }
    return v;
}

// --- 5x7 Monospace Fire ASCII Font ---
// 1: '.'  2: ':'  3: '^'  4: '+'  5: '*'  6: '='  7: '%'  8: '#'  9: '@'
float fireGlyph(int id, ivec2 p) {
    if (p.x < 0 || p.x > 4 || p.y < 0 || p.y > 6) return 0.0;
    int row = 0;
    if (id == 1) { // '.'
        if (p.y == 5) row = 4;
    } else if (id == 2) { // ':'
        if (p.y == 2 || p.y == 5) row = 4;
    } else if (id == 3) { // '^' (flickering flame tip!)
        if (p.y == 1) row = 4;       // 00100
        else if (p.y == 2) row = 10; // 01010
        else if (p.y == 3) row = 17; // 10001
    } else if (id == 4) { // '+'
        if (p.y == 1 || p.y == 2 || p.y == 4 || p.y == 5) row = 4;
        else if (p.y == 3) row = 31;
    } else if (id == 5) { // '*'
        if (p.y == 1 || p.y == 5) row = 21;
        else if (p.y == 2 || p.y == 4) row = 14;
        else if (p.y == 3) row = 31;
    } else if (id == 6) { // '='
        if (p.y == 2 || p.y == 4) row = 31;
    } else if (id == 7) { // '%'
        if (p.y == 1) row = 25;
        else if (p.y == 2) row = 26;
        else if (p.y == 3) row = 4;
        else if (p.y == 4) row = 11;
        else if (p.y == 5) row = 19;
    } else if (id == 8) { // '#'
        if (p.y == 1 || p.y == 3 || p.y == 5) row = 10;
        else if (p.y == 2 || p.y == 4) row = 31;
    } else if (id >= 9) { // '@'
        if (p.y == 1 || p.y == 5) row = 14;
        else if (p.y == 2) row = 17;
        else if (p.y == 3) row = 23;
        else if (p.y == 4) row = 21;
    }
    return float((row >> (4 - p.x)) & 1);
}

// Compute turbulent fire heat (0..1) rising from the bottom edge (uv.y == 1.0)
float computeFireHeat(vec2 uv) {
    // h = 0.0 at very bottom edge, rising upward to 1.0 at top of screen
    float h = clamp(1.0 - uv.y, 0.0, 1.0);

    // Tall flame tongues reach ~38% up the screen; quick reject above 0.65
    if (h > 0.65) return 0.0;

    // Stretch horizontally into natural vertical flame columns
    vec2 p = vec2(uv.x * 9.5, h * 3.8);

    // First warp layer: slow billowing upward draft + gentle horizontal sway
    vec2 q = vec2(
        fbm(p * 0.9 + vec2(0.0, -time * 0.85)),
        fbm(p * 1.1 + vec2(5.2, -time * 1.25))
    );

    // Second warp layer: fine curling flame tongues & licking tips
    float n = fbm(p * 1.45 + q * 1.65 + vec2(sin(time * 0.6) * 0.35, -time * 1.95));

    // Vary flame height organically across the screen width so it looks like a real fireline
    float heightProfile = 0.24 + 0.14 * noise2D(vec2(uv.x * 5.0, time * 0.35))
                        + 0.06 * sin(uv.x * 11.0 + time * 0.9);

    // Heat decays as we rise above the bottom edge, sculpted by turbulent noise n
    float verticalFalloff = 1.0 - smoothstep(0.0, heightProfile * 1.65, h);
    float heat = verticalFalloff * (0.42 + 0.95 * n) - h * 0.82;

    // Extra hot roaring ember bed right along the bottom ~6%
    heat += smoothstep(0.08, 0.0, h) * 0.42;

    return clamp(heat, 0.0, 1.0);
}

// Rising glowing green embers / sparks drifting above the main fire
float computeEmber(vec2 cellIdx, vec2 uv) {
    float h = clamp(1.0 - uv.y, 0.0, 1.0);
    if (h < 0.06 || h > 0.72) return 0.0;

    // Scroll ember columns upward
    float colSeed = hash21(vec2(cellIdx.x, 7.13));
    float speed = 3.5 + colSeed * 4.5;
    float yScroll = cellIdx.y + floor(time * speed);
    float sparkHash = hash21(vec2(cellIdx.x, yScroll));

    // Sparse sparks that fade out higher up
    float threshold = mix(0.985, 0.996, smoothstep(0.10, 0.68, h));
    if (sparkHash > threshold) {
        float flicker = 0.55 + 0.45 * sin(time * 9.0 + sparkHash * 100.0);
        return flicker * (1.0 - smoothstep(0.25, 0.70, h));
    }
    return 0.0;
}

// Copper-chloride / wildfire green flame colour ramp (deep emerald -> bright lime -> mint-white core)
vec3 greenFlamePalette(float heat) {
    vec3 deepEmerald = vec3(0.06, 0.28, 0.12);
    vec3 wildfireGrn = vec3(0.18, 0.74, 0.30);
    vec3 acidLime    = vec3(0.64, 0.94, 0.34);
    vec3 mintWhite   = vec3(0.91, 1.00, 0.82);

    vec3 col = mix(deepEmerald, wildfireGrn, smoothstep(0.05, 0.38, heat));
    col = mix(col, acidLime, smoothstep(0.38, 0.74, heat));
    col = mix(col, mintWhite, smoothstep(0.74, 0.98, heat));
    return col;
}

void main() {
    vec2 uv = v_texcoord;
    vec2 res = vec2(textureSize(tex, 0));

    vec4 origSample = texture(tex, uv);
    vec3 orig = origSample.rgb;

    // Separate bare wallpaper canvas from windows
    float bgDist = length(orig - FLAME_BG);
    float isWindow = smoothstep(0.008, 0.022, bgDist);

    // Fine 7x11 monospace ASCII grid for high-detail curling flames
    vec2 cellSize = vec2(7.0, 11.0);
    vec2 fragPx = uv * res;
    vec2 cellIdx = floor(fragPx / cellSize);
    vec2 cellCenterUV = (cellIdx + 0.5) * cellSize / res;

    // Map local cell position to 5x7 glyph with crisp 1px padding
    vec2 cellLocal = fract(fragPx / cellSize);
    ivec2 glyphCoord = ivec2(floor(cellLocal * vec2(6.0, 8.0))) - ivec2(0, 0);

    float heat = computeFireHeat(cellCenterUV);
    float ember = computeEmber(cellIdx, cellCenterUV);

    // Pick fire ASCII glyph based on heat (or spark glyph for rising embers)
    int glyphId = 0;
    if (heat > 0.04) {
        if (heat > 0.88)      glyphId = 9; // '@' roaring white-hot core
        else if (heat > 0.74) glyphId = 8; // '#'
        else if (heat > 0.60) glyphId = 7; // '%'
        else if (heat > 0.46) glyphId = 5; // '*'
        else if (heat > 0.33) glyphId = 4; // '+'
        else if (heat > 0.21) glyphId = 3; // '^' flickering tips
        else if (heat > 0.11) glyphId = 2; // ':'
        else                  glyphId = 1; // '.'
    } else if (ember > 0.05) {
        glyphId = (ember > 0.55) ? 5 : 1; // '*' or '.'
    }

    float gMask = (glyphId > 0) ? fireGlyph(glyphId, glyphCoord) : 0.0;
    float intensity = max(heat, ember * 0.85);
    vec3 flameCol = (heat > 0.04) ? greenFlamePalette(heat) : vec3(0.72, 0.98, 0.48);

    // --- 1. Bare Wallpaper Path: Full Roaring Green ASCII Flames + Ambient Upward Glow ---
    // Soft emerald upward glow cast onto the dark sky above the flames
    float h = clamp(1.0 - uv.y, 0.0, 1.0);
    float skyGlow = exp(-h * 4.5) * (0.14 + 0.04 * sin(time * 2.3 + uv.x * 4.0));
    vec3 bgResult = orig + vec3(0.08, 0.32, 0.12) * skyGlow;

    // Warm cell underglow + razor-sharp luminous ASCII fire characters
    bgResult += flameCol * heat * heat * 0.28;
    bgResult = mix(bgResult, max(bgResult, flameCol * (0.65 + 0.45 * intensity)), gMask * smoothstep(0.03, 0.22, intensity));

    // --- 2. Window Path: Subtle Green ASCII Flames Shining Through Windows ---
    float origLum = luma(orig);
    float textProtect = 1.0 - smoothstep(0.26, 0.70, origLum) * 0.78;

    vec3 winResult = orig + flameCol * heat * 0.020 * textProtect;
    winResult = mix(winResult, max(winResult, flameCol * (0.38 + 0.34 * intensity)), gMask * smoothstep(0.05, 0.28, intensity) * 0.26 * textProtect);

    vec3 finalCol = mix(bgResult, winResult, isWindow);
    fragColor = vec4(clamp(finalCol, 0.0, 1.0), origSample.a);
}
