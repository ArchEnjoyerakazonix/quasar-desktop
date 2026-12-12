#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_time;
    vec2 u_resolution;
    float u_rain;
    float u_thunder;
    float u_fire;
    float u_wind;
    float u_forest;
    float u_lofi;
    float u_waves;
    float u_alpha;
    float u_snow;
    float u_blizzard;
    float u_pad1;
    float u_pad2;
} ubuf;

// Fast pseudorandom hash
float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// ── 1. Anime Rain Needles Layer ───────────────────────────────────────────────
float rainNeedleLayer(float rx, float ry, float colW, float cellH, float speed, float streakLen, float lineW, float t, float seed, float densityThresh) {
    float col = floor(rx / colW);
    float h = hash11(col * 12.9898 + seed * 78.233);
    if (h < densityThresh) return 0.0;

    // Sub-column organic jitter so drops don't fall in static vertical tracks
    float subX = (hash11(col * 4.31 + seed * 19.7) - 0.5) * colW * 0.7;
    float distX = abs(mod(rx, colW) - colW * 0.5 - subX);
    float line = smoothstep(lineW, 0.0, distX);
    if (line <= 0.0) return 0.0;

    // Vertical fall with per-drop speed variation
    float dropSpeed = speed * (0.85 + 0.30 * hash11(col * 9.13 + seed * 3.1));
    float distY = mod(ry - t * dropSpeed + hash11(col * 31.41 + seed * 11.3) * cellH, cellH);

    // Motion-blurred tapered needle profile
    float tail = smoothstep(cellH - streakLen, cellH, distY);
    float head = 1.0 - smoothstep(cellH - 18.0, cellH, distY);
    float streak = tail * head;

    return line * streak * (0.45 + 0.55 * h);
}

vec4 renderRain(vec2 uv, float intensity, float t) {
    if (intensity <= 0.005) return vec4(0.0);

    vec2 px = uv * ubuf.u_resolution;

    // Natural anime wind slant (~8.5 degrees)
    const float cosA = 0.9890;
    const float sinA = 0.1478;
    float rx = cosA * px.x - sinA * px.y;
    float ry = sinA * px.x + cosA * px.y;

    // Density threshold scales gracefully with intensity slider:
    // Low intensity (0.1 - 0.3) = rare delicate streaks; High intensity = brisk anime rain
    float threshFar = mix(0.92, 0.68, clamp(intensity, 0.0, 1.0));
    float threshMid = mix(0.94, 0.72, clamp(intensity, 0.0, 1.0));

    // Layer 1: Distant fine drizzle (background depth)
    float l1 = rainNeedleLayer(rx, ry, 28.0, 480.0, 2700.0, 110.0, 0.85, t, 1.0, threshFar);

    // Layer 2: Main crisp anime needles (midground)
    float l2 = rainNeedleLayer(rx, ry, 52.0, 620.0, 4100.0, 210.0, 1.15, t, 2.0, threshMid);

    float totalRain = l1 * 0.40 + l2 * 0.75;
    if (totalRain <= 0.001) return vec4(0.0);

    vec3 rainCol = vec3(0.86, 0.93, 1.00);
    float alpha = totalRain * clamp(intensity * 1.25, 0.0, 0.85);

    return vec4(rainCol, 1.0) * alpha;
}

// ── 2. Thunder Distant Flash ──────────────────────────────────────────────────
vec4 renderThunder(vec2 uv, float intensity, float t) {
    if (intensity <= 0.005) return vec4(0.0);

    // Realistic rolling distant flash every 7-14 seconds
    float cycle = mod(t, 11.0);
    float flash1 = smoothstep(0.0, 0.08, cycle) * (1.0 - smoothstep(0.08, 0.45, cycle));
    float flash2 = smoothstep(0.2, 0.25, cycle) * (1.0 - smoothstep(0.25, 0.60, cycle)) * 0.7;
    float flash = max(flash1, flash2);

    float skyFalloff = (1.0 - uv.y * 0.85);
    vec4 flashCol = vec4(0.55, 0.75, 1.0, 1.0) * flash * skyFalloff * intensity * 0.35;
    return flashCol;
}

// ── 3. Campfire Embers & Warm Hearth ──────────────────────────────────────────
vec4 renderFire(vec2 uv, float intensity, float t) {
    if (intensity <= 0.005) return vec4(0.0);

    float vis = clamp(intensity * 1.5 + 0.1, 0.0, 1.0);
    vec4 col = vec4(0.0);

    // Warm hearth ambient base glow
    float bottomDist = distance(uv, vec2(0.5, 1.05));
    float glow = exp(-bottomDist * 2.8) * (0.75 + 0.25 * sin(t * 3.5 + uv.x * 5.0));
    col += vec4(1.0, 0.45, 0.12, 1.0) * glow * 0.45;

    // Floating dancing embers
    for (int i = 0; i < 24; i++) {
        float fi = float(i);
        float hx = hash11(fi * 13.37);
        float speed = 0.18 + hash11(fi * 7.19) * 0.32;
        float y = fract(1.0 - (t * speed + hash11(fi * 23.41)));
        float x = hx + sin(t * 1.6 + fi * 2.1) * 0.08 * (1.0 - y);
        float size = 0.005 + hash11(fi * 5.71) * 0.006;

        float d = distance(uv, vec2(x, y));
        float ember = exp(-d / size * 2.2);
        ember *= smoothstep(0.03, 0.25, y) * (1.0 - smoothstep(0.65, 0.95, y));

        vec3 emberCol = mix(vec3(1.0, 0.82, 0.25), vec3(1.0, 0.22, 0.03), y);
        col += vec4(emberCol, 1.0) * ember * 0.95;
    }

    return col * vis;
}

// ── 4. Wind & Drifting Mist ───────────────────────────────────────────────────
vec4 renderWind(vec2 uv, float intensity, float t) {
    if (intensity <= 0.005) return vec4(0.0);

    float wave1 = sin(uv.x * 3.5 - t * 1.2 + uv.y * 2.5);
    float wave2 = cos(uv.x * 2.2 - t * 0.7 - uv.y * 1.8);
    float mist = (wave1 * 0.5 + wave2 * 0.5) * 0.5 + 0.5;
    mist = smoothstep(0.60, 0.96, mist);

    return vec4(0.85, 0.93, 1.0, 1.0) * mist * intensity * 0.28;
}

// ── 5. Forest Fireflies ───────────────────────────────────────────────────────
vec4 renderForest(vec2 uv, float intensity, float t) {
    if (intensity <= 0.005) return vec4(0.0);

    vec4 col = vec4(0.0);
    for (int i = 0; i < 18; i++) {
        float fi = float(i);
        float hx = hash11(fi * 17.81);
        float hy = hash11(fi * 29.43);
        float speed = 0.07 + hash11(fi * 3.14) * 0.10;

        vec2 pos = vec2(
            fract(hx + sin(t * speed + fi) * 0.09),
            fract(hy + cos(t * (speed * 0.85) + fi * 1.6) * 0.09)
        );

        float d = distance(uv, pos);
        float pulse = 0.5 + 0.5 * sin(t * 3.2 + fi * 2.4);
        float fly = exp(-d / 0.009 * 2.8) * pulse;
        col += vec4(0.72, 1.0, 0.35, 1.0) * fly * 0.85;
    }

    return col * intensity;
}

// ── 6. Lo-Fi Aesthetic ────────────────────────────────────────────────────────
vec4 renderLofi(vec2 uv, float intensity, float t) {
    return vec4(0.0);
}

// ── 7. Alpha Waves / Deep Focus Pulse ─────────────────────────────────────────
vec4 renderAlpha(vec2 uv, float intensity, float t) {
    if (intensity <= 0.005) return vec4(0.0);

    float breath = 0.5 + 0.5 * sin(t * 0.8);
    float edge = max(0.0, max(abs(uv.x - 0.5) - 0.32, abs(uv.y - 0.5) - 0.32));
    float aura = smoothstep(0.0, 0.22, edge) * breath;

    vec4 auraCol = mix(vec4(0.35, 0.52, 1.0, 1.0), vec4(0.12, 0.85, 0.75, 1.0), sin(t * 0.5) * 0.5 + 0.5);
    return auraCol * aura * intensity * 0.35;
}

// ── 8. Procedural Snow Particle Grid Layer ────────────────────────────────────
float snowLayer(vec2 uv, float scale, float speed, float t, float blizzard, float aspect) {
    vec2 st = vec2(uv.x * aspect, uv.y);
    st.x += (1.0 - uv.y) * (0.08 + blizzard * 0.28);
    st.y -= t * speed;
    st.x += sin(t * 0.9 + uv.y * 3.5) * 0.035;

    vec2 id = floor(st * scale);
    vec2 gv = fract(st * scale) - 0.5;

    float acc = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 offset = vec2(float(x), float(y));
            vec2 cellId = id + offset;
            vec2 rnd = hash22(cellId);

            vec2 pos = (rnd - 0.5) * 0.72;
            pos.x += sin(t * (1.1 + rnd.y * 1.4) + rnd.x * 6.28) * 0.14;
            pos.y += cos(t * (0.9 + rnd.x * 1.1) + rnd.y * 6.28) * 0.08;

            float d = length(gv - offset - pos);
            float rad = 0.05 + rnd.x * 0.06;
            float flake = smoothstep(rad, 0.0, d);
            flake = flake * flake;
            acc += flake * (0.45 + 0.55 * rnd.y);
        }
    }
    return acc;
}

vec4 renderSnow(vec2 uv, float intensity, float blizzard, float t) {
    if (intensity <= 0.005 && blizzard <= 0.005) return vec4(0.0);

    float combined = clamp(intensity + blizzard * 0.85, 0.0, 1.0);
    float aspect = ubuf.u_resolution.x / max(ubuf.u_resolution.y, 1.0);

    // Layer 1: Background small dense flakes
    float l1 = snowLayer(uv, 34.0, 0.10 + blizzard * 0.18, t, blizzard, aspect);
    // Layer 2: Midground crisp drifting snowflakes
    float l2 = snowLayer(uv, 18.0, 0.15 + blizzard * 0.24, t, blizzard, aspect);
    // Layer 3: Foreground fluffy snowflakes
    float l3 = snowLayer(uv, 9.0,  0.22 + blizzard * 0.32, t, blizzard, aspect);

    float totalSnow = l1 * 0.45 + l2 * 0.75 + l3 * 0.95;
    vec4 col = vec4(0.95, 0.98, 1.0, 1.0) * totalSnow;

    // Subtle gentle blizzard drift mist
    if (blizzard > 0.02) {
        float breeze = sin(uv.x * 2.5 - t * 1.5 + uv.y * 1.8) * cos(uv.x * 1.8 + t * 1.1);
        float haze = smoothstep(0.55, 0.98, breeze * 0.5 + 0.5) * blizzard * 0.12;
        col += vec4(0.88, 0.93, 1.0, 1.0) * haze;
    }

    return col * combined;
}

void main() {
    vec2 uv = qt_TexCoord0;
    float t = ubuf.u_time;

    vec4 acc = vec4(0.0);

    acc += renderThunder(uv, ubuf.u_thunder, t);
    acc += renderRain(uv, ubuf.u_rain, t);
    acc += renderFire(uv, ubuf.u_fire, t);
    acc += renderForest(uv, ubuf.u_forest, t);
    acc += renderWind(uv, ubuf.u_wind, t);
    acc += renderAlpha(uv, ubuf.u_alpha, t);
    acc += renderLofi(uv, ubuf.u_lofi, t);
    acc += renderSnow(uv, ubuf.u_snow, ubuf.u_blizzard, t);

    acc.a = clamp(acc.a, 0.0, 1.0);
    fragColor = acc * ubuf.qt_Opacity;
}
