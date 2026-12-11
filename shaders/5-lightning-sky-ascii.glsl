#version 300 es
precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
uniform float time;
out vec4 fragColor;

// Exact storm-night black sky #050708 -> RGB(5, 7, 8)
const vec3 SKY_BG = vec3(5.0 / 255.0, 7.0 / 255.0, 8.0 / 255.0);

float luma(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// --- Hash & Noise Helpers ---
float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.5);
    return fract(p.x * p.y);
}

float noise1D(float x) {
    float i = floor(x);
    float f = fract(x);
    return mix(hash11(i), hash11(i + 1.0), f);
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
        p = rot * p * 2.03 + vec2(11.3, 23.7);
        a *= 0.5;
    }
    return v;
}

// --- 5x7 Monospace Storm & Lightning ASCII Font ---
// 1: '.'  2: ':'  3: '-'  4: '~'  5: '+'  6: '*'  7: '/'  8: '\'  9: '|'  10: '%'  11: '#'  12: '@'
float stormGlyph(int id, ivec2 p) {
    if (p.x < 0 || p.x > 4 || p.y < 0 || p.y > 6) return 0.0;
    int row = 0;
    if (id == 1) { // '.'
        if (p.y == 5) row = 4;
    } else if (id == 2) { // ':'
        if (p.y == 2 || p.y == 5) row = 4;
    } else if (id == 3) { // '-'
        if (p.y == 3) row = 14;
    } else if (id == 4) { // '~'
        if (p.y == 2) row = 12;
        else if (p.y == 3) row = 19;
        else if (p.y == 4) row = 6;
    } else if (id == 5) { // '+'
        if (p.y == 1 || p.y == 2 || p.y == 4 || p.y == 5) row = 4;
        else if (p.y == 3) row = 31;
    } else if (id == 6) { // '*'
        if (p.y == 1 || p.y == 5) row = 21;
        else if (p.y == 2 || p.y == 4) row = 14;
        else if (p.y == 3) row = 31;
    } else if (id == 7) { // '/'
        if (p.y == 1) row = 1;
        else if (p.y == 2) row = 2;
        else if (p.y == 3) row = 4;
        else if (p.y == 4) row = 8;
        else if (p.y == 5) row = 16;
    } else if (id == 8) { // '\'
        if (p.y == 1) row = 16;
        else if (p.y == 2) row = 8;
        else if (p.y == 3) row = 4;
        else if (p.y == 4) row = 2;
        else if (p.y == 5) row = 1;
    } else if (id == 9) { // '|'
        if (p.y >= 1 && p.y <= 5) row = 4;
    } else if (id == 10) { // '%'
        if (p.y == 1) row = 25;
        else if (p.y == 2) row = 26;
        else if (p.y == 3) row = 4;
        else if (p.y == 4) row = 11;
        else if (p.y == 5) row = 19;
    } else if (id == 11) { // '#'
        if (p.y == 1 || p.y == 3 || p.y == 5) row = 10;
        else if (p.y == 2 || p.y == 4) row = 31;
    } else if (id >= 12) { // '@'
        if (p.y == 1 || p.y == 5) row = 14;
        else if (p.y == 2) row = 17;
        else if (p.y == 3) row = 23;
        else if (p.y == 4) row = 21;
    }
    return float((row >> (4 - p.x)) & 1);
}

// Sharp jagged fractal displacement for dramatic lightning bolts
float boltJitter(float y, float seed) {
    return (noise1D(y * 6.5 + seed * 37.1) - 0.5) * 0.17
         + (noise1D(y * 16.0 + seed * 91.3) - 0.5) * 0.065
         + (noise1D(y * 38.0 + seed * 173.7) - 0.5) * 0.022;
}

// Evaluate one slow, lingering, cinematic lightning strike slot.
void evaluateStrike(vec2 uv, float slotIdx, float localT, out float core, out float corona, out float slope, out float flash, out vec2 originUV) {
    core = 0.0;
    corona = 0.0;
    slope = 0.0;
    flash = 0.0;
    originUV = vec2(0.5, 0.0);

    float fireRoll = hash11(slotIdx * 13.37 + 1.9);
    if (fireRoll < 0.16) return;

    float startOffset = 0.30 + hash11(slotIdx * 29.71) * 1.60;
    float age = localT - startOffset;
    // Lingers dramatically for ~1.85 seconds so you really see the crack, restrike, and afterglow!
    if (age < 0.0 || age > 1.85) return;

    // Cinematic moody envelope: crack -> sustained surge -> secondary restrike -> slow haunting fade
    float surge1   = smoothstep(0.0, 0.06, age) * exp(-age * 2.8);
    float restrike = exp(-pow((age - 0.42) * 5.5, 2.0)) * 0.85;
    float afterglow = smoothstep(0.05, 0.25, age) * exp(-age * 1.55) * 0.52;
    // Subtle electric crackle shimmer during the linger
    float crackle = 0.88 + 0.12 * sin(age * 38.0 + slotIdx * 9.0);
    flash = clamp((surge1 + restrike + afterglow) * crackle, 0.0, 1.0);

    float seed = slotIdx * 17.31 + 3.7;
    float startX = 0.12 + hash11(seed) * 0.76;
    float drift = (hash11(seed + 4.1) - 0.5) * 0.32;
    float maxY = 0.78 + hash11(seed + 8.3) * 0.22;
    originUV = vec2(startX, 0.06);

    // Watch the bolt tear downward from the clouds over 0.20s!
    float reachY = min(maxY, smoothstep(0.0, 0.20, age) * maxY);

    // --- Main jagged bolt (slightly wider and more legible) ---
    if (uv.y <= reachY) {
        float bx = startX + drift * uv.y + boltJitter(uv.y, seed);
        float bxNext = startX + drift * (uv.y + 0.015) + boltJitter(uv.y + 0.015, seed);
        slope = (bxNext - bx) / 0.015;

        float dist = abs(uv.x - bx);
        float tipTaper = 1.0 - smoothstep(maxY * 0.75, maxY, uv.y) * 0.40;
        core = max(core, exp(-dist * 115.0) * tipTaper * flash);
        corona = max(corona, exp(-dist * 14.0) * tipTaper * flash * 0.88);
    }

    // --- 4 Dramatic Forking Branches ---
    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        float bSeed = seed + 41.7 * (fi + 1.0);
        float splitY = 0.14 + fi * 0.16 + hash11(bSeed) * 0.10;
        float bLen = 0.18 + hash11(bSeed + 2.3) * 0.24;
        if (uv.y >= splitY && uv.y <= min(reachY, splitY + bLen)) {
            float by = uv.y - splitY;
            float baseAtSplit = startX + drift * splitY + boltJitter(splitY, seed);
            float dir = (hash11(bSeed + 5.7) > 0.5) ? 1.0 : -1.0;
            float bSlope = dir * (0.38 + hash11(bSeed + 9.1) * 0.48);
            float fx = baseAtSplit + bSlope * by + boltJitter(uv.y, bSeed) * 0.60;

            float fDist = abs(uv.x - fx);
            float fFade = (1.0 - smoothstep(0.0, bLen, by)) * 0.82;
            float fCore = exp(-fDist * 155.0) * fFade * flash;
            if (fCore > core) {
                core = fCore;
                slope = bSlope;
            }
            corona = max(corona, exp(-fDist * 22.0) * fFade * flash * 0.62);
        }
    }
}

void main() {
    vec2 uv = v_texcoord;
    vec2 res = vec2(textureSize(tex, 0));

    vec4 origSample = texture(tex, uv);
    vec3 orig = origSample.rgb;

    // Separate bare storm-night sky from windows
    float bgDist = length(orig - SKY_BG);
    float isWindow = smoothstep(0.008, 0.022, bgDist);

    // Crisp 7x11 monospace ASCII grid
    vec2 cellSize = vec2(7.0, 11.0);
    vec2 fragPx = uv * res;
    vec2 cellIdx = floor(fragPx / cellSize);
    vec2 cellCenterUV = (cellIdx + 0.5) * cellSize / res;

    vec2 cellLocal = fract(fragPx / cellSize);
    ivec2 glyphCoord = ivec2(floor(cellLocal * vec2(6.0, 8.0)));

    // Storm slot duration ~3.6s; evaluate current + previous slot so lingering bolts never clip
    float slotDur = 3.6;
    float curSlot = floor(time / slotDur);
    float curLocalT = fract(time / slotDur) * slotDur;

    float c1, h1, s1, f1;
    vec2 o1;
    evaluateStrike(cellCenterUV, curSlot, curLocalT, c1, h1, s1, f1, o1);

    float c2, h2, s2, f2;
    vec2 o2;
    evaluateStrike(cellCenterUV, curSlot - 1.0, curLocalT + slotDur, c2, h2, s2, f2, o2);

    float boltCore = max(c1, c2);
    float boltCorona = max(h1, h2);
    float boltSlope = (c1 >= c2) ? s1 : s2;
    float totalFlash = clamp(f1 + f2, 0.0, 1.0);
    vec2 flashOrigin = (f1 >= f2) ? o1 : o2;

    // --- Brooding, Slow-Drifting Storm Clouds across the upper sky ---
    vec2 cloudUV = cellCenterUV * vec2(3.6, 2.8) + vec2(time * 0.018, -time * 0.004);
    float cloudDensity = fbm(cloudUV);
    float cloudMask = (1.0 - smoothstep(0.05, 0.62, cellCenterUV.y)) * smoothstep(0.28, 0.80, cloudDensity);

    // Distant deep thunderhead sheet-lightning rumble glowing inside the clouds
    float rumblePulse = pow(max(0.0, sin(time * 0.7 + cloudDensity * 5.0)), 6.0) * 0.25;
    float sheetLight = cloudMask * (totalFlash * exp(-length(cellCenterUV - flashOrigin) * 1.45) * 0.85 + rumblePulse);

    // Ambient brooding clouds (always subtly visible on the bare black sky!)
    float ambientCloud = cloudMask * 0.32;

    // Combine strike core + ionized corona + illuminated thunderheads
    float signal = clamp(boltCore * 1.35 + boltCorona * 0.68 + sheetLight * 0.55, 0.0, 1.0);

    // --- Choose Moody Storm / Lightning ASCII Glyph ---
    int glyphId = 0;
    if (boltCore > 0.58) {
        glyphId = 12; // '@' incandescent core
    } else if (boltCore > 0.30) {
        glyphId = 11; // '#' hot bolt
    } else if (boltCore > 0.11) {
        if (boltSlope > 0.22)       glyphId = 8; // '\'
        else if (boltSlope < -0.22) glyphId = 7; // '/'
        else                        glyphId = 9; // '|'
    } else if (signal > 0.38) {
        glyphId = 10; // '%'
    } else if (signal > 0.23) {
        glyphId = 6;  // '*'
    } else if (signal > 0.13) {
        glyphId = 5;  // '+'
    } else if (signal > 0.06) {
        glyphId = 2;  // ':'
    } else if (signal > 0.025) {
        glyphId = 1;  // '.'
    }

    // Subtle brooding cloud glyphs on the bare sky when no bolt is right on top
    int cloudGlyphId = 0;
    if (ambientCloud > 0.20)      cloudGlyphId = 4; // '~'
    else if (ambientCloud > 0.12) cloudGlyphId = 3; // '-'
    else if (ambientCloud > 0.06) cloudGlyphId = 2; // ':'

    // Gentle diagonal storm rain streaks on the bare sky
    float rainCol = cellIdx.x + floor(cellIdx.y * 0.22);
    float rainSpeed = 14.0 + hash11(rainCol * 3.1) * 8.0;
    float rainHash = hash21(vec2(rainCol, cellIdx.y - floor(time * rainSpeed)));
    float rainMask = (rainHash > 0.986) ? stormGlyph(7, glyphCoord) * (0.14 + 0.30 * totalFlash) : 0.0;

    float gMask = (glyphId > 0) ? stormGlyph(glyphId, glyphCoord) : 0.0;
    float cMask = (cloudGlyphId > 0) ? stormGlyph(cloudGlyphId, glyphCoord) : 0.0;

    // Moody midnight-storm palette: deep slate-indigo -> brooding violet -> electric silver-white
    vec3 cloudSlate   = vec3(0.14, 0.18, 0.28);
    vec3 stormIndigo  = vec3(0.28, 0.34, 0.62);
    vec3 moodyViolet  = vec3(0.62, 0.56, 0.92);
    vec3 silverArc    = vec3(0.84, 0.91, 1.00);
    vec3 iceWhite     = vec3(0.97, 0.99, 1.00);

    vec3 boltCol = mix(stormIndigo, moodyViolet, smoothstep(0.06, 0.42, signal));
    boltCol = mix(boltCol, silverArc, smoothstep(0.35, 0.70, boltCore + signal * 0.35));
    boltCol = mix(boltCol, iceWhite, smoothstep(0.62, 0.92, boltCore));

    // --- 1. Bare Black Storm Sky Path ---
    vec3 skyResult = orig;
    // Ambient brooding cloud deck + moody indigo sheet-lightning wash
    skyResult += cloudSlate * ambientCloud * 0.55;
    skyResult = mix(skyResult, max(skyResult, cloudSlate * 1.15), cMask * (0.45 + 0.55 * totalFlash));
    skyResult += mix(stormIndigo, moodyViolet, 0.35) * (sheetLight * 0.48 + boltCorona * 0.38);
    skyResult += rainMask * vec3(0.38, 0.46, 0.66);
    skyResult = mix(skyResult, max(skyResult, boltCol * (0.65 + 0.55 * signal)), gMask * smoothstep(0.02, 0.16, signal));

    // --- 2. Window Path: Slow, Dramatic ASCII Lightning Shining Through Windows ---
    float origLum = luma(orig);
    float textProtect = 1.0 - smoothstep(0.26, 0.70, origLum) * 0.76;

    float winSignal = clamp(boltCore * 1.25 + boltCorona * 0.48, 0.0, 1.0);
    vec3 winResult = orig + boltCol * (winSignal * 0.036 + sheetLight * 0.018) * textProtect;
    winResult = mix(winResult, max(winResult, boltCol * (0.46 + 0.46 * winSignal)), gMask * smoothstep(0.03, 0.20, winSignal) * 0.38 * textProtect);

    vec3 finalCol = mix(skyResult, winResult, isWindow);
    fragColor = vec4(clamp(finalCol, 0.0, 1.0), origSample.a);
}
