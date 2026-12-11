#version 300 es
precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
uniform float time;
out vec4 fragColor;

// Exact swamp wallpaper water color #0a150c -> RGB(10, 21, 12)
const vec3 SWAMP_BG = vec3(10.0 / 255.0, 21.0 / 255.0, 12.0 / 255.0);

// --- Smooth 2D Noise for organic swamp water shimmer ---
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

// --- 5x7 Monospace ASCII Bitmap Font ---
// 1: '.'  2: ':'  3: '-'  4: '~'  5: '='  6: '+'  7: '*'  8: '#'  9: '@'
float asciiGlyph(int id, ivec2 p) {
    if (p.x < 0 || p.x > 4 || p.y < 0 || p.y > 6) return 0.0;
    int row = 0;
    if (id == 1) { // '.'
        if (p.y == 5) row = 4;
    } else if (id == 2) { // ':'
        if (p.y == 2 || p.y == 5) row = 4;
    } else if (id == 3) { // '-'
        if (p.y == 3) row = 14;
    } else if (id == 4) { // '~'
        if (p.y == 2) row = 12;      // 01100
        else if (p.y == 3) row = 19; // 10011
        else if (p.y == 4) row = 6;  // 00110
    } else if (id == 5) { // '='
        if (p.y == 2 || p.y == 4) row = 31;
    } else if (id == 6) { // '+'
        if (p.y == 1 || p.y == 2 || p.y == 4 || p.y == 5) row = 4;
        else if (p.y == 3) row = 31;
    } else if (id == 7) { // '*'
        if (p.y == 1 || p.y == 5) row = 21;
        else if (p.y == 2 || p.y == 4) row = 14;
        else if (p.y == 3) row = 31;
    } else if (id == 8) { // '#'
        if (p.y == 1 || p.y == 3 || p.y == 5) row = 10;
        else if (p.y == 2 || p.y == 4) row = 31;
    } else if (id == 9) { // '@'
        if (p.y == 1 || p.y == 5) row = 14;
        else if (p.y == 2) row = 17;
        else if (p.y == 3) row = 23;
        else if (p.y == 4) row = 21;
    }
    return float((row >> (4 - p.x)) & 1);
}

// --- 2D SDF Helpers for the Shaded Micro-ASCII Duck ---
float sdCircle(vec2 p, vec2 c, float r) {
    return length(p - c) - r;
}

float sdEllipse(vec2 p, vec2 c, vec2 r) {
    vec2 d = (p - c) / r;
    return (length(d) - 1.0) * min(r.x, r.y);
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

// Slow, serene meandering swim path across the swamp pond
vec2 duckPos(float t) {
    float x = 0.50 + 0.28 * sin(t * 0.052) + 0.05 * cos(t * 0.11);
    float y = 0.53 + 0.18 * sin(t * 0.076 + 0.7) + 0.04 * cos(t * 0.04);
    return vec2(x, y);
}

// Delicate, tight water ripples + trailing wake rings behind the duck
float computeRipples(vec2 uv, float aspect, vec2 dPos, out float distToDuck) {
    // Perspective oval squash (1.65 on Y) for natural pond surface rings
    vec2 delta = (uv - dPos) * vec2(aspect, 1.65);
    float d = length(delta);
    distToDuck = d;

    // Crisp, thin, slowly drifting concentric ripple crests tight around the duck
    float phase = d * 88.0 - time * 1.15;
    float crest = pow(max(0.0, sin(phase)), 5.0);
    float nearEnvelope = smoothstep(0.020, 0.046, d) * exp(-d * 7.8);
    float localRipples = crest * nearEnvelope;

    // Trailing wake rings spawned gently along the duck's recent path
    float wake = 0.0;
    for (int i = 1; i <= 5; i++) {
        float age = float(i) * 1.45;
        vec2 pastPos = duckPos(time - age);
        float dp = length((uv - pastPos) * vec2(aspect, 1.65));
        float targetR = 0.024 + age * 0.019;
        float ring = exp(-pow((dp - targetR) * 58.0, 2.0));
        float fade = exp(-age * 0.36);
        wake += ring * fade * 0.85;
    }

    return clamp(localRipples + wake, 0.0, 1.0);
}

// Evaluate our shaded micro-ASCII rubber duck in local coords p (x right, y down, waterline at y=0.50).
// Returns true if pixel belongs to the duck or its water reflection.
bool evalMicroAsciiDuck(vec2 fragPx, vec2 duckPx, bool facingRight, out vec3 outCol, out float outAlpha) {
    outCol = vec3(0.0);
    outAlpha = 0.0;

    // Fine micro-ASCII grid matching the dense artistic style of the ASCII lighthouse
    vec2 dCell = vec2(4.0, 6.0);
    vec2 dCellCenter = (floor(fragPx / dCell) + 0.5) * dCell;

    // Scale = 38px per SDF unit -> duck is ~65px wide x 52px tall (cute & detailed!)
    vec2 p = (dCellCenter - duckPx) / 38.0;
    if (!facingRight) p.x = -p.x;

    // Quick bounding box reject
    if (abs(p.x) > 1.25 || p.y < -0.95 || p.y > 0.85) return false;

    // Local glyph pixel coordinate inside the 4x6 micro-cell mapped to 5x7 font
    vec2 local = fract(fragPx / dCell);
    ivec2 gp = ivec2(floor(local * vec2(5.0, 7.0)));

    // --- Soft shimmering reflection under the waterline ---
    if (p.y > 0.50 && p.y < 0.78 && abs(p.x + 0.05) < 0.65) {
        float w = 0.5 + 0.5 * sin(p.x * 16.0 + time * 2.4 + p.y * 20.0);
        float fade = (1.0 - smoothstep(0.50, 0.78, p.y)) * (1.0 - smoothstep(0.30, 0.65, abs(p.x + 0.05)));
        if (fade * w > 0.14) {
            float g = asciiGlyph(4, gp); // '~'
            outCol = vec3(0.68, 0.70, 0.26) * (0.45 + 0.55 * w);
            outAlpha = g * fade * 0.65;
            return true;
        }
        return false;
    }

    // --- Analytical 2D SDF Rubber Duck Silhouette ---
    float dHead = sdCircle(p, vec2(0.36, -0.34), 0.34);
    float dBody = sdEllipse(p, vec2(-0.08, 0.24), vec2(0.60, 0.34));
    float dNeck = sdSegment(p, vec2(0.30, -0.14), vec2(0.18, 0.14)) - 0.19;
    float dTail = sdSegment(p, vec2(-0.48, 0.16), vec2(-0.76, -0.08)) - 0.135;

    float dDuck = smin(dHead, dBody, 0.22);
    dDuck = smin(dDuck, dNeck, 0.18);
    dDuck = smin(dDuck, dTail, 0.16);
    // Clean buoyancy clip right at waterline y = 0.50
    dDuck = max(dDuck, p.y - 0.50);

    // Cute rounded tangerine bill
    float dBeak = sdEllipse(p, vec2(0.75, -0.26), vec2(0.21, 0.085));

    // Cute glossy dark eye with tiny catchlight
    float dEye = sdCircle(p, vec2(0.49, -0.39), 0.085);
    float dWing = sdEllipse(p, vec2(-0.14, 0.22), vec2(0.30, 0.15));

    vec3 col = vec3(0.0);
    float lit = 0.0;
    int glyphId = 0;

    if (dEye < 0.0) {
        col = vec3(0.09, 0.11, 0.08);
        glyphId = 9; // '@' dark glossy eye
        float g = asciiGlyph(glyphId, gp);
        outCol = mix(vec3(0.18, 0.20, 0.14), col, g);
        outAlpha = 0.95;
        return true;
    }

    if (dBeak < 0.0 && dBeak < dDuck + 0.05) {
        float bLit = clamp(0.95 - (p.y + 0.26) * 2.2, 0.65, 1.05);
        col = vec3(0.98, 0.54, 0.15) * bLit;
        glyphId = (bLit > 0.85) ? 8 : 7; // '#' or '*'
        float g = asciiGlyph(glyphId, gp);
        outCol = mix(col * 0.28, col, g);
        outAlpha = 0.96;
        return true;
    }

    if (dDuck < 0.0) {
        // Warm top-right sunlit 3D shading across the buttercup-yellow duck
        lit = 0.84 - 0.34 * p.y + 0.16 * p.x;
        // Subtle tucked wing contour shading
        if (abs(dWing) < 0.055 && p.y > 0.16 && p.x < 0.10) {
            lit -= 0.16;
        } else if (dWing < 0.0 && p.y > 0.10) {
            lit += 0.08;
        }
        // Keep belly warmly lit (never too dark)
        lit = clamp(lit, 0.52, 1.06);

        vec3 yellowHi  = vec3(1.00, 0.92, 0.38);
        vec3 yellowMid = vec3(0.96, 0.80, 0.20);
        vec3 goldShade = vec3(0.84, 0.60, 0.14);
        col = mix(goldShade, yellowMid, smoothstep(0.52, 0.82, lit));
        col = mix(col, yellowHi, smoothstep(0.82, 1.04, lit));

        // Map lighting to ASCII density: = + * # @
        if (lit > 0.92)      glyphId = 8; // '#'
        else if (lit > 0.78) glyphId = 7; // '*'
        else if (lit > 0.64) glyphId = 6; // '+'
        else                 glyphId = 5; // '='

        float g = asciiGlyph(glyphId, gp);
        outCol = mix(col * 0.22, col, g);
        outAlpha = 0.96;
        return true;
    }

    return false;
}

void main() {
    vec2 uv = v_texcoord;
    vec2 res = vec2(textureSize(tex, 0));
    float aspect = res.x / res.y;

    vec4 origSample = texture(tex, uv);
    vec3 orig = origSample.rgb;

    // Monospace ASCII cell grid for water ripples
    vec2 cellSize = vec2(8.0, 12.0);
    vec2 fragPx = uv * res;
    vec2 cellIdx = floor(fragPx / cellSize);
    vec2 cellCenterUV = (cellIdx + 0.5) * cellSize / res;

    // Local coordinates inside ripple cell mapped to 5x7 glyph
    vec2 cellLocal = fract(fragPx / cellSize);
    ivec2 glyphCoord = ivec2(floor(cellLocal * vec2(7.0, 9.0))) - ivec2(1, 1);

    // Duck current position, facing direction, and gentle slow bob
    vec2 dPos = duckPos(time);
    vec2 dNext = duckPos(time + 0.08);
    bool facingRight = (dNext.x >= dPos.x);
    dPos.y += sin(time * 1.5) * 0.0025;

    // Compute ripple field at cell center (anchored at duck's waterline)
    vec2 waterlinePos = dPos + vec2(0.0, 0.016);
    float distToDuck;
    float ripple = computeRipples(cellCenterUV, aspect, waterlinePos, distToDuck);

    // Subtle organic water variation
    float swampTex = noise2D(cellCenterUV * vec2(16.0, 12.0) + vec2(time * 0.04, -time * 0.03));

    // Separate bare swamp wallpaper from windows
    float bgDist = length(orig - SWAMP_BG);
    float isWindow = smoothstep(0.010, 0.025, bgDist);

    // Pick delicate ASCII ripple glyph by intensity: . : - ~ =
    float ripSignal = ripple * (0.72 + 0.38 * swampTex);
    int ripGlyphId = 0;
    if (ripSignal > 0.62)      ripGlyphId = 5; // '='
    else if (ripSignal > 0.42) ripGlyphId = 4; // '~'
    else if (ripSignal > 0.24) ripGlyphId = 3; // '-'
    else if (ripSignal > 0.13) ripGlyphId = 2; // ':'
    else if (ripSignal > 0.06) ripGlyphId = 1; // '.'

    float ripMask = (ripGlyphId > 0) ? asciiGlyph(ripGlyphId, glyphCoord) : 0.0;

    // Swamp-jade to chartreuse ripple palette (soft warm highlight near duck)
    vec3 swampDeep   = vec3(0.22, 0.56, 0.30);
    vec3 swampBright = vec3(0.62, 0.86, 0.42);
    vec3 duckWarm    = vec3(0.92, 0.84, 0.44);
    vec3 ripCol = mix(swampDeep, swampBright, smoothstep(0.10, 0.70, ripSignal));
    ripCol = mix(ripCol, duckWarm, exp(-distToDuck * 14.0) * 0.40);

    // --- 1. Bare Swamp Wallpaper Path ---
    vec3 pondResult = orig + swampDeep * ripple * 0.16;
    pondResult = mix(pondResult, max(pondResult, ripCol * (0.55 + 0.45 * ripple)), ripMask * clamp(ripple * 1.4, 0.0, 1.0));

    // Draw the detailed shaded micro-ASCII yellow duck on the swamp pond
    vec3 duckCol;
    float duckAlpha;
    if (evalMicroAsciiDuck(fragPx, dPos * res, facingRight, duckCol, duckAlpha)) {
        pondResult = mix(pondResult, duckCol, duckAlpha);
    }

    // --- 2. Window Path: Delicate ASCII Ripples Shining Through ---
    float origLum = dot(orig, vec3(0.299, 0.587, 0.114));
    float textProtect = 1.0 - smoothstep(0.28, 0.72, origLum) * 0.72;

    vec3 winResult = orig + ripCol * ripple * 0.018 * textProtect;
    winResult = mix(winResult, max(winResult, ripCol * (0.42 + 0.36 * ripple)), ripMask * clamp(ripple * 1.2, 0.0, 1.0) * 0.36 * textProtect);

    vec3 finalCol = mix(pondResult, winResult, isWindow);
    fragColor = vec4(clamp(finalCol, 0.0, 1.0), origSample.a);
}
