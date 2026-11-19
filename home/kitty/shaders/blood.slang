#language slang 2026
// Blood: a cursor trail in the style of Silent Hill.
//
// A cursor jump drags a smear of blood from where the cursor was to where it
// lands: thin and streaky at the start, as from a dragged hand, full and wet
// at the end, where it pools and spatters forwards. Drips run down from its
// lower edge, slowing as they thicken, and some let a drop fall. Then it dries
// from glossy red to brown, cracks into flakes of rust and peels away upwards,
// with a little film grain over it all.
//
// It is drawn behind text: pixels that differ from the background colour
// (text, the cursor) show through, so the blood never hides what you type.
//
// Everything is derived from kitty's cursor move history, so smears from
// several jumps overlap, and each finishes even after the trail stops.
//
// Pipeline:
//     startgroup
//         animation_start cursor-trail-move
//         animation_stop 2400
//         animation_step 16
//         shaders blood
//     endgroup
// animation_stop, in ms, must be more than LIFETIME below.

import kitty_custom_shader_types;

// ── Colours, linear RGB (approximate sRGB hex in each comment) ──
// Fresh blood where it is thin, at edges and in drips. #b0101a
static const float3 BLOOD_COLOR = float3(0.4342, 0.0052, 0.0103);
// Fresh blood where it is thick. #7a0a0f
static const float3 BLOOD_DEEP_COLOR = float3(0.1946, 0.0030, 0.0052);
// The wet shine. accentBright #ff676c
static const float3 SHINE_COLOR = float3(1.0, 0.1356, 0.1500);
// Dried blood. #4a1d14
static const float3 DRIED_COLOR = float3(0.0685, 0.0110, 0.0060);
// Rust, on the cracked edges as it flakes away. ash #9a4728
static const float3 RUST_COLOR = float3(0.3231, 0.0630, 0.0212);

// ── Look ──
// Overall opacity of the effect, from 0 to 1.
static const float OPACITY = 0.85;
// How much text and the cursor show through the blood, from 0 (hidden) to 1.
static const float TEXT_THROUGH = 0.85;
// Width of the smear where the cursor lands, in cursor heights.
static const float SMEAR_WIDTH = 0.8;
// Most drips for one move, 0 to 32.
static const int MAX_DRIPS = 28;
// Longest drip, in cursor heights.
static const float DRIP_LENGTH = 6.0;
// Drops of spatter thrown forwards where the cursor lands, 0 to 32.
static const int SPATTER = 8;
// Flakes that peel away as it dries, 0 to 24.
static const int FLAKES = 12;
// Strength of the film grain, 0 to 1.
static const float GRAIN = 0.22;

// ── Timing, in seconds ──
// How long the smear takes to reach the new cursor position.
static const float PAINT_TIME = 0.12;
// When it starts to dry, and when it is dry.
static const float DRY_START = 0.5;
static const float DRY_END = 1.2;
// From when it starts to flake away, and how long that takes.
static const float FLAKE_START = 1.1;
static const float FLAKE_TIME = 0.6;
// How long the effect of one move lasts. Derived, no need to change it.
static const float LIFETIME = FLAKE_START + FLAKE_TIME + 0.5;

static const float TAU = 6.28318530718;

// ── Noise ──
// Hash functions from Dave Hoskins
static float4
bl_hash43(float3 p) {
    float4 p4 = frac(float4(p.xyzx) * float4(0.1031, 0.1030, 0.0973, 0.1099));
    p4 += dot(p4, p4.wzxy + 33.33);
    return frac((p4.xxyz + p4.yzzw) * p4.zywx);
}

static float
bl_hash12(float2 p) {
    float3 p3 = frac(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return frac((p3.x + p3.y) * p3.z);
}

static float
bl_noise(float2 p) {
    float2 i = floor(p);
    float2 f = frac(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = bl_hash12(i);
    float b = bl_hash12(i + float2(1.0, 0.0));
    float c = bl_hash12(i + float2(0.0, 1.0));
    float e = bl_hash12(i + float2(1.0, 1.0));
    return lerp(lerp(a, b, u.x), lerp(c, e, u.x), u.y);
}

static float
bl_fbm(float2 p) {
    float v = 0.5 * bl_noise(p);
    v += 0.25 * bl_noise(p * 2.03 + 17.1);
    v += 0.125 * bl_noise(p * 4.01 + 41.7);
    return v / 0.875;
}

static float2
bl_rotate(float2 v, float a) {
    float c = cos(a), s = sin(a);
    return float2(c * v.x - s * v.y, s * v.x + c * v.y);
}

// Smooth minimum, joins a drip to its bead.
static float
smin(float a, float b, float k) {
    float h = saturate(0.5 + 0.5 * (b - a) / k);
    return lerp(b, a, h) - k * h * (1.0 - h);
}

static void
over(inout float4 acc, float3 col, float a) {
    a = saturate(a);
    acc = float4(col * a, a) + acc * (1.0 - a);
}

static float4
rect_center_and_size(float4 edges, float2 pixelDims) {
    float2 lb = float2(edges.x, edges.w) * pixelDims;
    float2 rt = float2(edges.y, edges.z) * pixelDims;
    return float4((lb + rt) * 0.5, abs(rt - lb));
}

// Colour of blood at age t (seconds since it landed): depth 0 is thin, 1 thick.
static float3
blood_color(float t, float depth) {
    float3 wet = lerp(BLOOD_COLOR, BLOOD_DEEP_COLOR, depth);
    float dry = smoothstep(DRY_START, DRY_END, t);
    return lerp(wet, lerp(DRIED_COLOR * 1.6, DRIED_COLOR, depth), dry);
}

// How wet blood of age t still is, for the shine.
static float
wetness(float t) {
    return 1.0 - smoothstep(DRY_START * 0.8, DRY_END * 0.8, t);
}

// ── One cursor move ──
// px: pixel; s: cursor height in pixels; t: seconds since the move.
static void
draw_move(float2 px, float2 from, float2 to, float s, float t, float seed, inout float4 acc) {
    float2 path = to - from;
    float len = max(length(path), 1.0);
    float2 dir = path / len;
    float2 perp = float2(-dir.y, dir.x);
    float head = saturate(t / PAINT_TIME);

    // Flaking: the dried blood cracks into pieces that go one by one, the
    // oldest end of the smear first.
    float2 fp = px - from;
    float uf = saturate(dot(fp, dir) / len);
    float fl = saturate((t - FLAKE_START - uf * 0.25) / FLAKE_TIME);
    float crack = bl_noise(px / s * 3.2 + seed);
    crack = 0.65 * crack + 0.35 * bl_noise(px / s * 9.0 + seed * 1.3);
    float keep = smoothstep(fl * 1.15 - 0.04, fl * 1.15, crack);
    float rustEdge = (1.0 - smoothstep(fl * 1.15, fl * 1.15 + 0.08, crack)) * step(0.001, fl);
    if (keep <= 0.0) return;

    // ── The smear ──
    float u = dot(fp, dir) / len;
    float v = dot(fp, perp);
    float uc = saturate(u);
    float along = uc * len / s;
    float hw = s * SMEAR_WIDTH * 0.5 * (0.2 + 0.8 * pow(uc, 0.6)) * (0.7 + 0.6 * bl_noise(float2(along * 0.8, seed)));
    float dSmear = max(abs(v) - hw, max(-u * len, (u - head) * len));
    // Drag streaks along the direction of the move, gappy where it is thin
    float streak = bl_noise(float2(v / s * 11.0 + seed, along * 0.12));
    float dryBrush = pow(1.0 - uc, 1.4) * 0.65;
    float aSmear = saturate(0.5 - dSmear) * smoothstep(dryBrush - 0.06, dryBrush + 0.06, streak);
    float tSmear = t - uc * PAINT_TIME;
    float depth = saturate(-dSmear / max(hw, 1.0)) * lerp(0.4, 1.0, streak);
    float3 col = blood_color(tSmear, depth);
    // Shine along the upper edge of a fresh smear
    float shine = smoothstep(0.55, 0.85, v / max(hw, 1.0) * sign(perp.y + 1e-4)) * wetness(tSmear) * 0.3;
    col = lerp(col, SHINE_COLOR * 0.75, shine * step(dSmear, 0.0));
    over(acc, col, aSmear);

    // ── The pool where the cursor lands ──
    float tPool = t - PAINT_TIME;
    if (tPool > 0.0) {
        float2 pq = px - to;
        float pa = atan2(pq.y, pq.x);
        float grow = 1.0 - exp(-tPool * 14.0);
        float rp = s * SMEAR_WIDTH * 0.45 * (0.75 + 0.45 * bl_noise(float2(pa * 1.6 + seed, seed))) * grow;
        // Pushed forwards, the way the cursor was moving
        float dPool = length(pq - dir * s * 0.12 * grow) - rp;
        float aPool = saturate(0.5 - dPool);
        float pdepth = saturate(-dPool / max(rp, 1.0));
        float3 pc = blood_color(tPool, pdepth * 0.9 + 0.1);
        // A highlight up and to the left on a wet pool
        float hl = 1.0 - smoothstep(0.0, rp * 0.28, length(pq - float2(-0.3, 0.35) * rp));
        pc = lerp(pc, SHINE_COLOR * 0.8, hl * wetness(tPool) * 0.7);
        over(acc, pc, aPool);
    }

    // ── Spatter thrown forwards from the landing ──
    float dirAngle = atan2(dir.y, dir.x);
    for (int i = 0; i < clamp(SPATTER, 0, 32); i++) {
        float4 h = bl_hash43(float3(float(i), seed, 13.0));
        float ts = t - PAINT_TIME - h.z * 0.05;
        if (ts < 0.0) continue;
        float ang = dirAngle + (h.x - 0.5) * 2.4;
        float dist = s * lerp(0.55, 2.9, pow(h.y, 1.6));
        float2 dpos = float2(cos(ang), sin(ang));
        // Flies out fast and lands
        float2 pos = to + dpos * dist * (1.0 - exp(-ts * 40.0));
        float rad = s * lerp(0.03, 0.14, pow(h.w, 2.5));
        float elong = 1.0 + 1.8 * h.z * saturate(dist / (2.0 * s));
        float2 lq = bl_rotate(px - pos, -ang);
        float dDrop = (length(lq / float2(elong, 1.0)) - rad);
        // The little tail a flying drop leaves behind it
        float2 tq = lq - float2(rad * elong * 1.9, 0.0);
        dDrop = min(dDrop, length(tq) - rad * 0.38);
        float aDrop = saturate(0.5 - dDrop);
        over(acc, blood_color(ts, 0.3), aDrop);
    }

    // ── Drips running down from the lower edge ──
    float side = perp.y > 0.0 ? -1.0 : 1.0;
    int nd = clamp(int(len / (s * 0.45)) + 4, 0, clamp(MAX_DRIPS, 0, 32));
    for (int j = 0; j < nd; j++) {
        float4 h = bl_hash43(float3(float(j), seed, 29.0));
        float4 h2 = bl_hash43(float3(seed, float(j), 71.0));
        // More towards the landing, where there is more blood
        float ud = pow(h.x, 0.6);
        float t0 = ud * PAINT_TIME + 0.04 + h.y * 0.3;
        float td = t - t0;
        if (td < 0.0) continue;
        float hwd = s * SMEAR_WIDTH * 0.5 * (0.2 + 0.8 * pow(ud, 0.6));
        float2 a = from + path * ud + perp * side * hwd * 0.7;
        float Lmax = s * DRIP_LENGTH * lerp(0.25, 1.0, pow(h.z, 1.5));
        float k = lerp(1.2, 2.4, h.w);
        float L = Lmax * (1.0 - exp(-k * td));
        float wt = s * lerp(0.06, 0.11, h2.x);
        // Below the anchor, in pixels
        float dy = a.y - px.y;
        float yc = clamp(dy, 0.0, L);
        float meander = s * 0.05 * sin(yc / s * 2.3 + h2.y * TAU);
        float w = wt * lerp(1.0, 0.55, yc / max(L, 1.0));
        float dStream = max(abs(px.x - a.x - meander) - w, max(-dy, dy - L));
        float rb = max(wt * 1.4, 1.2);
        float2 bc = float2(a.x + s * 0.05 * sin(L / s * 2.3 + h2.y * TAU), a.y - L - rb * 0.2);
        float dBead = length(px - bc) - rb;
        float dDrip = smin(dStream, dBead, wt * 0.8);
        float aDrip = saturate(0.5 - dDrip);
        float dd = saturate(-dDrip / max(rb, 1.0));
        float3 dc = blood_color(td, dd * 0.8);
        // Wet shine down the left of the stream and on the bead
        float sx = (px.x - a.x - meander) / max(w, 0.5);
        float shineS = smoothstep(-0.75, -0.45, sx) * (1.0 - smoothstep(-0.35, -0.05, sx)) * step(0.0, dy) * step(dy, L);
        float shineB = 1.0 - smoothstep(0.0, rb * 0.4, length(px - bc - float2(-0.35, 0.35) * rb));
        dc = lerp(dc, SHINE_COLOR * 0.8, max(shineS * 0.5, shineB * 0.85) * wetness(td));
        over(acc, dc, aDrip);

        // Some let go of a drop once they have run out
        if (h2.z > 0.4) {
            float tRelease = 0.3 + h2.w * 0.45;
            float tf = td - tRelease;
            if (tf > 0.0 && tf < 0.5) {
                float fall = 0.5 * 28.0 * s * tf * tf;
                float Lrel = Lmax * (1.0 - exp(-k * tRelease));
                float2 dp = float2(bc.x, a.y - Lrel - rb - fall);
                float stretch = 1.0 + min(tf * 4.0, 1.2);
                float dFall = length((px - dp) / float2(1.0, stretch)) - rb * 0.95;
                over(acc, blood_color(td, 0.2), saturate(0.5 - dFall) * (1.0 - smoothstep(0.35, 0.5, tf)));
            }
        }
    }

    // ── Dry, crack and peel ──
    if (acc.a > 0.0 && fl > 0.0) {
        float3 c = acc.rgb / acc.a;
        c = lerp(c, RUST_COLOR, rustEdge * 0.9);
        acc = float4(c * acc.a, acc.a) * keep;
    }
}

// Flakes of dried blood and rust that peel away upwards.
static void
draw_flakes(float2 px, float2 from, float2 to, float s, float t, float seed, inout float4 acc) {
    for (int m = 0; m < clamp(FLAKES, 0, 24); m++) {
        float4 h = bl_hash43(float3(float(m), seed, 41.0));
        float4 h2 = bl_hash43(float3(seed, float(m), 53.0));
        float tf = t - FLAKE_START - h.x * FLAKE_TIME * 0.8;
        float life = lerp(0.35, 0.6, h.y);
        if (tf < 0.0 || tf > life) continue;
        float u = tf / life;
        float2 o = lerp(from, to, h.z) + float2(h2.x - 0.5, h2.y - 0.5) * s * 0.6;
        float2 pos = o + float2(0.0, s * 1.6 * tf * tf + s * 0.3 * tf) + float2(sin(tf * 6.0 + h.w * TAU) * s * 0.25 * tf, 0.0);
        float ang = h2.z * TAU + tf * (h.w - 0.5) * 10.0;
        float2 lq = bl_rotate(px - pos, -ang);
        float size = s * lerp(0.05, 0.11, h2.w) * (1.0 - 0.4 * u);
        // An irregular chip
        float dFlake = max(abs(lq.x) - size, abs(lq.y) - size * 0.55) + bl_noise(lq / max(size, 1.0) * 2.0 + h.x * 10.0) * size * 0.5;
        float3 fc = lerp(DRIED_COLOR * 1.8, RUST_COLOR, smoothstep(0.0, 0.6, u));
        over(acc, fc, saturate(0.5 - dFlake) * (1.0 - u * u));
    }
}

public float4
fragment_main(float4 color, KittyTextures t, KittyCustomShaderData d) {
    float2 pixelDims = float2(d.viewport_size_pixels) * t.viewport.zw;
    float2 px = t.pos * pixelDims;

    float4 acc = float4(0.0);
    for (int i = 7; i >= 0; i--) {
        float age = d.cursor_trail_history_age[i / 4][i % 4];
        if (age < 0.0 || age >= LIFETIME) continue;
        float4 from = rect_center_and_size(d.cursor_trail_history_from[i], pixelDims);
        float4 to = rect_center_and_size(d.cursor_trail_history_to[i], pixelDims);
        float s = max(max(to.z, to.w), 1.0);
        float2 lo = min(from.xy, to.xy) - float2(3.2, DRIP_LENGTH + 7.0) * s;
        float2 hi = max(from.xy, to.xy) + float2(3.2, 3.5) * s;
        if (any(px < lo) || any(px > hi)) continue;
        float seed = frac(dot(to.xy - from.xy, float2(0.1371, 0.2113)) + dot(to.xy, float2(0.0173, 0.0291))) * 1000.0;
        float4 m = float4(0.0);
        draw_move(px, from.xy, to.xy, s, age, seed, m);
        draw_flakes(px, from.xy, to.xy, s, age, seed, m);
        acc = m + acc * (1.0 - m.a);
    }
    if (acc.a <= 0.0) return color;

    // Film grain over the blood, moving every frame
    float grain = bl_hash12(floor(px) + float2(float(d.frame_counter % 1024u) * 7.31, 3.7)) - 0.5;
    acc.rgb *= 1.0 + GRAIN * grain;

    float3 c = color.a > 0.0 ? color.rgb / color.a : color.rgb;
    float span = max(length(d.foreground.rgb - d.background.rgb), 0.05);
    float content = smoothstep(0.03, 0.3, length(c - d.background.rgb) / span);
    float k = OPACITY * (1.0 - TEXT_THROUGH * content);
    if (d.cursor_trail_state > 0.5) {
        float4 e = d.cursor_trail_edge;
        if (t.pos.x >= e.x && t.pos.x <= e.y && t.pos.y >= e.w && t.pos.y <= e.z) k = 0.0;
    }
    return acc * k + color * (1.0 - acc.a * k);
}
