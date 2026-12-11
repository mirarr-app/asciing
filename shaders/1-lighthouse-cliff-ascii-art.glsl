#version 300 es
precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
uniform float time;
out vec4 fragColor;

const float PI = 3.14159265359;
// Exact wallpaper sky color #000000 -> RGB(0, 0, 0)
const vec3 WALLPAPER_BG = vec3(0.0, 0.0, 0.0);
// Exact lantern center on 1-lighthouse-cliff-ascii-art.png
const vec2 LANTERN_UV = vec2(0.89171, 0.70152);

// --- Smooth 2D Noise & fBm for painterly watercolor clouds ---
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
    mat2 rot = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        v += a * noise2D(p);
        p = rot * p * 2.03 + vec2(17.1, 31.7);
        a *= 0.5;
    }
    return v;
}

// --- 5x7 Monospace ASCII Bitmap Font ---
// Characters by density level 1..8: . : - = + * # %
float asciiGlyph(int level, ivec2 p) {
    if (p.x < 0 || p.x > 4 || p.y < 0 || p.y > 6) return 0.0;
    int row = 0;
    if (level == 1) { // '.'
        if (p.y == 5) row = 4; // 00100
    } else if (level == 2) { // ':'
        if (p.y == 2 || p.y == 5) row = 4; // 00100
    } else if (level == 3) { // '-'
        if (p.y == 3) row = 14; // 01110
    } else if (level == 4) { // '='
        if (p.y == 2 || p.y == 4) row = 31; // 11111
    } else if (level == 5) { // '+'
        if (p.y == 1 || p.y == 2 || p.y == 4 || p.y == 5) row = 4;
        else if (p.y == 3) row = 31;
    } else if (level == 6) { // '*'
        if (p.y == 1 || p.y == 5) row = 21; // 10101
        else if (p.y == 2 || p.y == 4) row = 14; // 01110
        else if (p.y == 3) row = 31; // 11111
    } else if (level == 7) { // '#'
        if (p.y == 1 || p.y == 3 || p.y == 5) row = 10; // 01010
        else if (p.y == 2 || p.y == 4) row = 31; // 11111
    } else if (level >= 8) { // '%'
        if (p.y == 1) row = 25; // 11001
        else if (p.y == 2) row = 26; // 11010
        else if (p.y == 3) row = 4;  // 00100
        else if (p.y == 4) row = 11; // 01011
        else if (p.y == 5) row = 19; // 10011
    }
    return float((row >> (4 - p.x)) & 1);
}

// Compute lighthouse beam intensity at a given UV
float computeBeam(vec2 uv, float aspect, out float distOut) {
    vec2 delta = (uv - LANTERN_UV) * vec2(aspect, 1.0);
    float dist = length(delta);
    distOut = dist;
    float angle = atan(delta.y, delta.x);

    // Gentle clockwise sweep (one full 360° revolution every ~26 seconds)
    float rot = time * 0.24;

    // Two opposite Fresnel lens beams
    float d1 = abs(atan(sin(angle - rot), cos(angle - rot)));
    float d2 = abs(atan(sin(angle - (rot + PI)), cos(angle - (rot + PI))));
    float minDiff = min(d1, d2);

    // Beam widens slightly with distance
    float halfWidth = 0.165 + 0.045 * smoothstep(0.0, 0.9, dist);
    float core = 1.0 - smoothstep(halfWidth * 0.30, halfWidth, minDiff);
    float soft = 1.0 - smoothstep(halfWidth * 0.05, halfWidth * 1.38, minDiff);

    // Subtle volumetric ray streaks along the beam angle
    float rays = 0.88 + 0.12 * noise2D(vec2(angle * 18.0, dist * 2.5 - time * 0.3));

    // Fade cleanly out of the lantern bulb and gently at far corners
    float nearMask = smoothstep(0.014, 0.055, dist);
    float farFade = 1.0 - smoothstep(1.05, 1.95, dist);

    return (core * 0.78 + soft * 0.22) * rays * nearMask * farFade;
}

// Painterly watercolor color & density at a given UV
void watercolorSky(vec2 uv, out vec3 col, out float density) {
    vec2 drift = vec2(time * 0.008, -time * 0.005);
    float n1 = fbm(uv * vec2(4.2, 3.6) + drift);
    float n2 = fbm(uv * vec2(9.0, 7.5) - vec2(n1 * 1.1) - drift * 0.6);
    density = clamp(n1 * 0.62 + n2 * 0.52, 0.0, 1.0);

    // Vertical blend: meadow chartreuse/green near bottom -> lavender/violet clouds up top
    float skyBlend = smoothstep(0.68, 0.22, uv.y + (n1 - 0.5) * 0.22);

    vec3 meadowDark  = vec3(0.28, 0.44, 0.18);
    vec3 meadowLight = vec3(0.74, 0.86, 0.42);
    vec3 meadowCol   = mix(meadowDark, meadowLight, smoothstep(0.25, 0.82, density));

    vec3 skyDeep     = vec3(0.40, 0.31, 0.64);
    vec3 skyLavender = vec3(0.76, 0.66, 0.92);
    vec3 skyHighlight = vec3(0.88, 0.84, 0.72);
    vec3 skyCol      = mix(skyDeep, skyLavender, smoothstep(0.22, 0.72, density));
    skyCol           = mix(skyCol, skyHighlight, smoothstep(0.70, 0.95, n2) * 0.35);

    col = mix(meadowCol, skyCol, skyBlend);
}

void main() {
    vec2 uv = v_texcoord;
    vec2 res = vec2(textureSize(tex, 0));
    float aspect = res.x / res.y;

    vec4 origSample = texture(tex, uv);
    vec3 orig = origSample.rgb;

    float dist;
    float beam = computeBeam(uv, aspect, dist);

    // Warm lantern bulb glow right at the lighthouse lantern
    float bulbGlow = exp(-dist * dist * 550.0) * (0.28 + 0.06 * sin(time * 3.0));
    vec3 lanternTint = vec3(0.96, 0.94, 0.72);

    // Mask out the lighthouse & cliff illustration in the bottom-right from ASCII
    // (Cliff sits roughly x > 0.73, y > 0.63; let's check if pixel is dark sky vs cliff vs window)
    float bgDist = length(orig - WALLPAPER_BG);
    float isWindow = smoothstep(0.008, 0.022, bgDist);

    // Check if the bare wallpaper is visible around the lighthouse (not covered by a window).
    // These three sky points right beside the lighthouse are exact WALLPAPER_BG when uncovered.
    bool p1 = length(texture(tex, vec2(0.76, 0.65)).rgb - WALLPAPER_BG) < 0.015;
    bool p2 = length(texture(tex, vec2(0.84, 0.72)).rgb - WALLPAPER_BG) < 0.015;
    bool p3 = length(texture(tex, vec2(0.96, 0.62)).rgb - WALLPAPER_BG) < 0.015;
    bool lighthouseUncovered = (p1 && p2 && p3);

    // Fast path when completely outside the beam
    if (beam < 0.004) {
        float glowAmt = lighthouseUncovered ? 0.40 : 0.20;
        fragColor = vec4(clamp(orig + bulbGlow * lanternTint * glowAmt, 0.0, 1.0), origSample.a);
        return;
    }

    // --- 1. Wallpaper Sky Path: Smooth painterly beam + glowing dust motes ---
    vec3 wcCol;
    float wcDens;
    watercolorSky(uv, wcCol, wcDens);

    // Subtle floating golden dust motes inside the beam
    vec2 moteGrid = floor(uv * vec2(48.0, 27.0));
    vec2 moteLocal = fract(uv * vec2(48.0, 27.0)) - 0.5;
    float moteRand = hash21(moteGrid);
    float mote = 0.0;
    if (moteRand > 0.965) {
        vec2 offset = vec2(sin(time * 0.7 + moteRand * 40.0), cos(time * 0.5 + moteRand * 25.0)) * 0.25;
        float dMote = length(moteLocal - offset);
        float twinkle = 0.5 + 0.5 * sin(time * 2.5 + moteRand * 60.0);
        mote = smoothstep(0.11, 0.01, dMote) * twinkle * beam;
    }

    vec3 skyResult = mix(orig, orig * 0.35 + wcCol * 0.88, beam * 0.88);
    skyResult += mote * vec3(1.0, 0.96, 0.68) * 0.85;

    // --- 2. Window Path: Crisp Monospace ASCII Lighting Effect ---
    vec2 cellSize = vec2(9.0, 14.0);
    vec2 fragPx = uv * res;
    vec2 cellIdx = floor(fragPx / cellSize);
    vec2 cellCenterUV = (cellIdx + 0.5) * cellSize / res;

    // Local coordinates inside cell mapped to 5x7 glyph with clean padding
    vec2 cellLocal = fract(fragPx / cellSize);
    ivec2 glyphCoord = ivec2(floor(cellLocal * vec2(7.0, 9.0))) - ivec2(1, 1);

    float cellDist;
    float cellBeam = computeBeam(cellCenterUV, aspect, cellDist);

    vec3 cellCol;
    float cellDens;
    watercolorSky(cellCenterUV, cellCol, cellDens);

    // Combine beam strength + painterly cloud density to pick ASCII character (. : - = + * # %)
    float asciiSignal = cellBeam * (0.35 + 0.85 * cellDens);
    int glyphLevel = int(clamp(floor(asciiSignal * 8.5), 0.0, 8.0));
    float glyphMask = (glyphLevel > 0) ? asciiGlyph(glyphLevel, glyphCoord) : 0.0;

    // Boost saturation/brightness slightly for luminous ASCII glyphs on dark windows
    vec3 asciiTint = mix(cellCol, vec3(0.84, 0.74, 1.0), 0.22 * smoothstep(0.65, 0.20, cellCenterUV.y));
    asciiTint = clamp(asciiTint * 1.18, 0.0, 1.0);

    // Keep foreground text crisp & readable while dark surfaces shimmer subtly with ASCII
    float origLum = dot(orig, vec3(0.299, 0.587, 0.114));
    float textProtect = 1.0 - smoothstep(0.28, 0.72, origLum) * 0.72;

    // Subtle soft ambient tint on the window + toned-down ASCII glyphs
    vec3 winResult = orig + cellCol * cellBeam * 0.022 * textProtect;
    winResult = mix(winResult, max(winResult, asciiTint * (0.40 + 0.32 * cellBeam)), glyphMask * cellBeam * 0.38 * textProtect);

    // When the bare wallpaper is visible, keep the ASCII lighthouse characters crisp
    // without drawing the window-ASCII overlay on top of them (sky pixels still get full beam!).
    bool isLighthouseChar = lighthouseUncovered && (uv.x > 0.74 && uv.y > 0.67);
    vec3 winFinal = isLighthouseChar ? orig : winResult;

    vec3 finalCol = mix(skyResult, winFinal, isWindow);
    finalCol += bulbGlow * lanternTint * (lighthouseUncovered ? 0.45 : 0.22);

    fragColor = vec4(clamp(finalCol, 0.0, 1.0), origSample.a);
}
