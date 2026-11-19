#language slang 2026
// Higanbana: a cursor trail of red spider lilies (Lycoris radiata).
//
// A cursor jump makes a cluster of spider lilies bloom where the cursor lands,
// and smaller ones spring up one after another along the path it took. Each
// flower opens from a bud: six narrow, wavy petals, then six long stamens that
// uncoil as they grow, tipped with pollen. The outer heads of the cluster face
// outwards, so they are drawn foreshortened. After a moment the flower
// withers: it darkens, chars from the inside out with an ember edge, and is
// carried off on the wind as smoke, petal flakes and ash.
//
// It is drawn behind text: pixels that differ from the background colour
// (text, the cursor) show through, so a bloom never hides what you type.
//
// Everything is derived from kitty's cursor move history, so blooms from
// several jumps overlap, and each finishes even after the trail stops.
//
// Pipeline:
//     startgroup
//         animation_start cursor-trail-move
//         animation_stop 3400
//         animation_step 16
//         shaders higanbana
//     endgroup
// animation_stop, in ms, must be more than LIFETIME below.

import kitty_custom_shader_types;

// ── Colours, linear RGB (the sRGB hex of the higanbana palette slot in each comment) ──
// The base of a petal, and the closed bud. #7a0f14
static const float3 BUD_COLOR = float3(0.1946, 0.0048, 0.0070);
// The body of a petal. accentDim #da353c
static const float3 PETAL_COLOR = float3(0.7011, 0.0356, 0.0452);
// Petal tips and the rolled-back edges that catch the light. accentBright #ff676c
static const float3 PETAL_TIP_COLOR = float3(1.0, 0.1356, 0.1500);
// The filaments of the stamens. accent #fa4748
static const float3 STAMEN_COLOR = float3(0.9560, 0.0630, 0.0648);
// The pollen at the stamen tips. gold #cda86d
static const float3 ANTHER_COLOR = float3(0.6105, 0.3916, 0.1529);
// The burning edge as a flower chars away. heat #ff5441
static const float3 EMBER_COLOR = float3(1.0, 0.0887, 0.0529);
// What is left once it has burnt: dark rust (ash #9a4728), then ash #5a4a44.
static const float3 CHAR_COLOR = float3(0.3231, 0.0630, 0.0212);
static const float3 ASH_COLOR = float3(0.1022, 0.0685, 0.0578);

// ── Look ──
// Overall opacity of the effect, from 0 to 1.
static const float OPACITY = 0.95;
// How much text and the cursor show through a bloom, from 0 (hidden) to 1.
static const float TEXT_THROUGH = 0.92;
// Strength of the soft red glow around a flower.
static const float GLOW = 0.22;
// Reach of the stamens of the main cluster, in cursor heights.
static const float BLOOM_SIZE = 1.9;
// Flower heads in the main cluster, 1 to 9.
static const int CLUSTER = 4;
// A clear zone around where the cursor lands, so you can read and type
// there: how much it is cleared (0 to 1), and its reach to the left and right
// of the cursor and above and below it, in cursor heights. Wider to the
// right, where you type.
static const float CLEAR = 0.9;
static const float4 CLEAR_REACH = float4(3.0, 9.0, 1.1, 1.1);
// Where the main cluster blooms: 1 is where the cursor lands, 0 where it left.
static const float BLOOM_AT = 1.0;
// Reach of the flowers along the path, in cursor heights.
static const float TRAIL_SIZE = 1.1;
// Distance between flowers along the path, in cursor heights.
static const float TRAIL_SPACING = 1.5;
// Most flowers along the path of one move, 0 to 24.
static const int MAX_TRAIL_FLOWERS = 16;
// Petal flakes each main head sheds as it withers, 0 to 24. Path flowers
// shed half as many.
static const int FLAKES = 12;
// The wind that carries a withering flower away, in flower sizes per second.
// Mostly up, as ash rises.
static const float2 WIND = float2(0.35, 1.0);

// ── Timing, in seconds ──
// The path flowers bloom in sequence over this time, from the old cursor
// position to the new one.
static const float SPREAD_TIME = 0.22;
// From bud to open flower.
static const float GROW_TIME = 0.45;
// Fully open.
static const float HOLD_TIME = 0.35;
// Withering and blowing away.
static const float FADE_TIME = 1.25;
// How long the effect of one move lasts. Derived, no need to change it.
static const float LIFETIME = SPREAD_TIME + 0.06 * 8.0 + GROW_TIME + HOLD_TIME + FADE_TIME + 0.3;

static const float PI = 3.14159265359;
static const float TAU = 6.28318530718;
static const float SECTOR = TAU / 6.0;

// ── Noise ──
// Hash functions from Dave Hoskins
static float4
hb_hash43(float3 p) {
    float4 p4 = frac(float4(p.xyzx) * float4(0.1031, 0.1030, 0.0973, 0.1099));
    p4 += dot(p4, p4.wzxy + 33.33);
    return frac((p4.xxyz + p4.yzzw) * p4.zywx);
}

static float
hb_hash12(float2 p) {
    float3 p3 = frac(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return frac((p3.x + p3.y) * p3.z);
}

static float
hb_noise(float2 p) {
    float2 i = floor(p);
    float2 f = frac(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = hb_hash12(i);
    float b = hb_hash12(i + float2(1.0, 0.0));
    float c = hb_hash12(i + float2(0.0, 1.0));
    float e = hb_hash12(i + float2(1.0, 1.0));
    return lerp(lerp(a, b, u.x), lerp(c, e, u.x), u.y);
}

// Three octaves, in [0, 1]
static float
hb_fbm(float2 p) {
    float v = 0.5 * hb_noise(p);
    v += 0.25 * hb_noise(p * 2.03 + 17.1);
    v += 0.125 * hb_noise(p * 4.01 + 41.7);
    return v / 0.875;
}

// ── Helpers ──
static float
ease_out_cubic(float x) {
    float y = 1.0 - x;
    return 1.0 - y * y * y;
}

// Overshoots a little before settling, like a petal springing open.
static float
ease_out_back(float x) {
    const float c1 = 1.1;
    const float c3 = c1 + 1.0;
    float y = x - 1.0;
    return 1.0 + c3 * y * y * y + c1 * y * y;
}

static float2
hb_rotate(float2 v, float a) {
    float c = cos(a), s = sin(a);
    return float2(c * v.x - s * v.y, s * v.x + c * v.y);
}

// Wrap an angle to [-PI, PI]
static float
wrap_angle(float a) {
    return a - TAU * floor((a + PI) / TAU);
}

// Index in 0..5 of a sector number that may be negative or above 5
static float
sector_index(float k) {
    return k - 6.0 * floor(k / 6.0);
}

// Premultiplied "over": src (straight colour, alpha) on top of acc.
static void
over(inout float4 acc, float3 col, float a) {
    a = saturate(a);
    acc = float4(col * a, a) + acc * (1.0 - a);
}

// Center and size of a cursor rectangle given in UV edges, in pixels.
static float4
rect_center_and_size(float4 edges, float2 pixelDims) {
    float2 lb = float2(edges.x, edges.w) * pixelDims;
    float2 rt = float2(edges.y, edges.z) * pixelDims;
    return float4((lb + rt) * 0.5, abs(rt - lb));
}

// ── One flower ──
// px: pixel; c: flower centre; R: reach of the stamens; rot: orientation;
// spin: +1 or -1, which way the stamens sweep; la: seconds since this flower
// started to bloom; tilt, squash: the head faces away from the viewer along
// tilt, so it is compressed by squash along that axis; nflakes: petal flakes.
static void
flower(float2 px, float2 c, float R, float rot, float spin, float seed, float la, float2 tilt, float squash, int nflakes, inout float4 acc) {
    if (la < 0.0 || la > GROW_TIME + HOLD_TIME + FADE_TIME + 0.3) return;
    float2 q0 = px - c;
    float windLen = length(WIND);
    if (length(q0) > R * (1.5 + 2.6 * windLen)) return;

    // Withering progress, 0 while growing and open, then up to 1.
    float f = saturate((la - GROW_TIME - HOLD_TIME) / FADE_TIME);

    // The withering flower is torn apart by turbulence and carried off by the
    // wind: displace where the flower is sampled, more as it fades.
    float2 q = q0;
    if (f > 0.0) {
        float2 nq = q0 / R * 2.2 + seed * 0.37;
        float2 turb = float2(hb_fbm(nq), hb_fbm(nq + float2(23.7, 9.1))) - 0.5;
        float gust = 0.4 + 0.6 * hb_fbm(q0 / R * 1.3 + seed);
        q -= R * (turb * 1.1 * f * sqrt(f) + WIND * 0.7 * f * f * gust);
    }

    // Into the head's own frame: foreshortened along tilt.
    float2 tperp = float2(-tilt.y, tilt.x);
    float2 ql = float2(dot(q, tilt) / squash, dot(q, tperp));
    // A gentle sway while it is open
    float sway = spin * 0.035 * sin(la * 3.1 + seed);
    float r = length(ql);
    float th = atan2(ql.y, ql.x) - rot - sway;

    // Growth: petals open first, stamens follow and uncoil.
    float gp = ease_out_cubic(saturate(la / (GROW_TIME * 0.75)));
    float gs = ease_out_back(saturate((la - GROW_TIME * 0.18) / (GROW_TIME * 0.82)));
    // Petals curl back a little more as they wilt
    float Lp = 0.56 * R * gp * (1.0 - 0.12 * f);
    float Ls = R * max(gs, 0.0);
    float curl = lerp(2.4, 1.0, saturate(gs));

    // ── Petals ── six narrow, wavy petals, each bent its own way. The three
    // nearest petals are tested, so a bent one is never cut off.
    float kc = round(th / SECTOR);
    float dPetal = 1e9;
    float sc = 0.0;
    float edge = 1.0;
    for (int o = -1; o <= 1; o++) {
        float kk = kc + float(o);
        float4 hp = hb_hash43(float3(sector_index(kk), seed, 23.0));
        float Lpk = Lp * lerp(0.82, 1.08, hp.x);
        float sweep = spin * 0.12 + (hp.y - 0.5) * 0.5;
        float s = r / max(Lpk, 1e-3);
        float ang = kk * SECTOR + (hp.z - 0.5) * 0.25 + sweep * s * s;
        float dth = wrap_angle(th - ang);
        float sck = saturate(s);
        // Widest a third of the way out, with crisped, wavy edges.
        float wp = R * 0.085 * pow(sin(PI * sck), 0.7) * (1.0 - 0.38 * sck) * (1.0 + 0.24 * sin(sck * 21.0 + hp.w * TAU)) * lerp(0.35, 1.0, gp);
        float pslope = 2.0 * sweep * s * r / max(Lpk, 1e-3);
        float across = r * abs(dth) / sqrt(1.0 + pslope * pslope);
        float dk = max(across - wp, r - Lpk);
        if (dk < dPetal) {
            dPetal = dk;
            sc = sck;
            edge = saturate(across / max(wp, 1e-3));
        }
    }
    float aPetal = saturate(0.5 - dPetal);
    float3 petalCol = lerp(BUD_COLOR, PETAL_COLOR, smoothstep(0.0, 0.45, sc) * gp);
    petalCol = lerp(petalCol, PETAL_TIP_COLOR, smoothstep(0.6, 1.0, sc) * 0.75);
    // Light down the midrib, darker where the edges roll under; a rim of
    // light on the crest of each wave of the edge.
    petalCol *= lerp(1.12, 0.62, edge * edge);
    petalCol = lerp(petalCol, PETAL_TIP_COLOR, smoothstep(0.75, 0.95, edge) * smoothstep(0.2, 0.6, sc) * 0.35);

    // ── Stamens ── six long filaments between the petals, each with its own
    // bend and a hooked tip that uncoils as it grows, ending in an anther.
    float2 qa = float2(r * cos(th), r * sin(th));
    float km0 = round(th / SECTOR - 0.5);
    float dStamen = 1e9;
    float dAnther = 1e9;
    float xs = 0.0;
    float ra = max(1.1, R * 0.03) * smoothstep(0.55, 0.95, gs);
    for (int o = -1; o <= 1; o++) {
        float kk = km0 + float(o);
        float4 hm = hb_hash43(float3(sector_index(kk), seed, 11.0));
        float Lsk = Ls * lerp(0.78, 1.05, hm.x);
        float bend = (hm.y - 0.5) * 0.9 + spin * 0.12;
        float hook = (hm.z > 0.5 ? 1.0 : -1.0) * lerp(0.25, 0.6, hm.w) * curl;
        float base = (kk + 0.5) * SECTOR + (hm.w - 0.5) * 0.4;
        float x = r / max(Lsk, 1e-3);
        float x4 = x * x * x * x;
        float phi = base + bend * x * x + hook * x4 * x;
        float slope = r * (2.0 * bend * x + 5.0 * hook * x4) / max(Lsk, 1e-3);
        float hw = max(0.55, R * 0.013 * (1.0 - 0.45 * saturate(x)));
        float dk = abs(r * wrap_angle(th - phi)) / sqrt(1.0 + slope * slope) - hw;
        dk = max(dk, r - Lsk);
        dk = max(dk, 0.1 * R - r);
        if (dk < dStamen) {
            dStamen = dk;
            xs = saturate(x);
        }
        float phit = base + bend + hook;
        dAnther = min(dAnther, length(qa - Lsk * float2(cos(phit), sin(phit))) - ra);
    }
    float aStamen = saturate(0.5 - dStamen) * smoothstep(0.0, 0.15, gs);
    float aAnther = saturate(0.5 - dAnther) * step(0.01, ra);

    // ── Core ──
    float dCore = r - 0.075 * R * gp;
    float aCore = saturate(0.5 - dCore);

    // ── Withering ── darken, char from inside out with a burning edge.
    float burnMask = 1.0;
    float ember = 0.0;
    if (f > 0.0) {
        float n = hb_fbm(ql / R * 4.5 + seed * 1.7);
        // Chars from the tips inwards, broken up by the noise
        float level = n * 0.75 + 0.25 * (1.0 - saturate(r / R));
        float front = f * 1.3 - 0.2;
        burnMask = smoothstep(front - 0.02, front + 0.02, level);
        ember = (1.0 - smoothstep(front, front + 0.09, level)) * burnMask;
        float wilt = smoothstep(0.0, 0.7, f);
        float3 dark = lerp(CHAR_COLOR, ASH_COLOR, f);
        petalCol = lerp(petalCol, dark, wilt * 0.6);
        petalCol = lerp(petalCol, EMBER_COLOR * 1.4, ember);
        burnMask *= 1.0 - f * f * f;
    }
    float3 stamenCol = lerp(STAMEN_COLOR, PETAL_TIP_COLOR, xs * 0.5);
    float3 antherCol = ANTHER_COLOR;
    if (f > 0.0) {
        float3 dark = lerp(CHAR_COLOR, ASH_COLOR, f);
        stamenCol = lerp(lerp(stamenCol, dark, smoothstep(0.0, 0.7, f) * 0.6), EMBER_COLOR * 1.4, ember);
        antherCol = lerp(antherCol, EMBER_COLOR, ember);
    }

    float life = 1.0 - smoothstep(0.75, 1.0, f);
    // Glow under the flower, gone once it starts to burn.
    float dmin = min(dPetal, dCore);
    float glow = GLOW * exp(-max(dmin, 0.0) / (0.07 * R)) * gp * (1.0 - smoothstep(0.0, 0.25, f)) * step(0.0, min(dmin, dStamen));
    over(acc, PETAL_COLOR, glow);
    over(acc, petalCol, aPetal * burnMask);
    over(acc, BUD_COLOR * 0.7, aCore * burnMask * life);
    over(acc, stamenCol, aStamen * burnMask);
    over(acc, antherCol, aAnther * burnMask);

    // ── Flakes ── pieces of petal that break off and ride the wind.
    if (f <= 0.0 || nflakes <= 0) return;
    for (int m = 0; m < nflakes; m++) {
        float4 h = hb_hash43(float3(float(m), seed, 3.7));
        float4 h2 = hb_hash43(float3(seed, float(m), 8.9));
        // Breaks off as the burning front reaches it
        float tb = h.x * FADE_TIME * 0.6;
        float life2 = lerp(0.55, 1.1, h.y);
        float tf = (la - GROW_TIME - HOLD_TIME) - tb;
        if (tf < 0.0 || tf > life2) continue;
        float u = tf / life2;
        // Starts somewhere on a petal
        float pa = rot + SECTOR * floor(h.z * 6.0) + (h2.x - 0.5) * 0.3;
        float pr = 0.56 * R * lerp(0.25, 0.95, h2.y);
        float2 o = pr * float2(cos(pa), sin(pa));
        o = tilt * o.x * squash + tperp * o.y;
        float2 outward = normalize(o + float2(1e-3, 0.0));
        // Pushed out, then carried off by the wind, fluttering
        float drag = (1.0 - exp(-2.0 * tf)) / 2.0;
        float2 pos = o + outward * R * 0.9 * drag + WIND * R * lerp(0.7, 1.3, h.w) * tf * tf * 0.9;
        pos.x += R * 0.12 * sin(tf * lerp(4.0, 8.0, h2.z) + h.w * TAU) * tf;
        // A sliver of petal, tumbling
        float ang = h2.w * TAU + tf * (h.z - 0.5) * 12.0;
        float2 lq = hb_rotate(q0 - pos, -ang);
        float size = R * lerp(0.035, 0.07, h2.z) * (1.0 - 0.5 * u);
        float dFlake = (length(lq / float2(1.0, 0.38)) - size) * 0.38;
        float aFlake = saturate(0.5 - dFlake) * (1.0 - u * u);
        // Burns as it flies: ember, then ash
        float flicker = 0.75 + 0.25 * sin(tf * 30.0 + h.x * TAU);
        float3 fc = lerp(PETAL_COLOR, EMBER_COLOR * 1.3 * flicker, smoothstep(0.0, 0.35, u));
        fc = lerp(fc, ASH_COLOR, smoothstep(0.45, 0.95, u));
        over(acc, fc, aFlake);
    }
}

// ── One cursor move ──
static void
draw_move(float2 px, float2 from, float2 to, float s, float age, float seed, inout float4 acc) {
    float2 path = to - from;
    float len = length(path);
    float2 dir = len > 0.0 ? path / len : float2(1.0, 0.0);
    float2 perp = float2(-dir.y, dir.x);

    // Flowers along the path, blooming from the old position to the new.
    int n = clamp(int(floor(len / (TRAIL_SPACING * s))), 0, clamp(MAX_TRAIL_FLOWERS, 0, 24));
    for (int j = 0; j < n; j++) {
        float4 h = hb_hash43(float3(float(j), seed, 5.0));
        float u = (float(j) + 1.0 + (h.x - 0.5) * 0.5) / float(n + 1);
        float bu = abs(u - BLOOM_AT);
        // Smaller farther from the main cluster
        float R = TRAIL_SIZE * s * lerp(0.75, 1.15, h.y) * lerp(1.0, 0.7, bu);
        float2 c = lerp(from, to, u) + perp * (h.z - 0.5) * 2.6 * s;
        float spin = h.w > 0.5 ? 1.0 : -1.0;
        float delay = (1.0 - bu) * SPREAD_TIME;
        flower(px, c, R, h.w * TAU, spin, seed + float(j) * 7.31, age - delay, float2(1.0, 0.0), 1.0, FLAKES / 2, acc);
    }

    // The main cluster: heads around a centre, facing outwards.
    float2 anchor = lerp(from, to, BLOOM_AT);
    float aDelay = SPREAD_TIME;
    float R0 = BLOOM_SIZE * s;
    int nh = clamp(CLUSTER, 1, 9);
    float4 hc = hb_hash43(float3(seed, 2.3, 1.1));
    for (int j = 1; j < nh; j++) {
        float4 h = hb_hash43(float3(float(j), seed, 9.0));
        float a = hc.x * TAU + TAU * float(j - 1) / float(nh - 1) + (h.x - 0.5) * 0.5;
        float2 u = float2(cos(a), sin(a));
        float2 c = anchor + u * R0 * lerp(0.32, 0.42, h.y);
        float spin = (j % 2 == 0) ? 1.0 : -1.0;
        flower(px, c, R0 * lerp(0.72, 0.84, h.z), h.w * TAU, spin, seed + 31.7 * float(j), age - aDelay - 0.06 * float(j), u, 0.62, FLAKES, acc);
    }
    float mainR = nh > 1 ? R0 * 0.88 : R0;
    flower(px, anchor, mainR, hc.y * TAU, hc.z > 0.5 ? 1.0 : -1.0, seed + 3.3, age - aDelay, float2(1.0, 0.0), 1.0, FLAKES, acc);
}

public float4
fragment_main(float4 color, KittyTextures t, KittyCustomShaderData d) {
    float2 pixelDims = float2(d.viewport_size_pixels) * t.viewport.zw;
    float2 px = t.pos * pixelDims;
    float reachPerScale = max(BLOOM_SIZE, TRAIL_SIZE) * (2.0 + 2.6 * length(WIND));

    float4 acc = float4(0.0);
    // Oldest first, so newer blooms are drawn on top
    for (int i = 7; i >= 0; i--) {
        float age = d.cursor_trail_history_age[i / 4][i % 4];
        if (age < 0.0 || age >= LIFETIME) continue;
        float4 from = rect_center_and_size(d.cursor_trail_history_from[i], pixelDims);
        float4 to = rect_center_and_size(d.cursor_trail_history_to[i], pixelDims);
        // A beam cursor is thin and an underline short, so use the larger side.
        float scale = max(max(to.z, to.w), 1.0);
        float reach = reachPerScale * scale;
        if (any(px < min(from.xy, to.xy) - reach) || any(px > max(from.xy, to.xy) + reach)) continue;
        // Stable for the life of the move
        float seed = frac(dot(to.xy - from.xy, float2(0.1371, 0.2113)) + dot(to.xy, float2(0.0173, 0.0291))) * 1000.0;
        float4 m = float4(0.0);
        draw_move(px, from.xy, to.xy, scale, age, seed, m);
        // Keep the line around the landing clear, softly
        float2 dl = (px - to.xy) / scale;
        float2 e = dl / float2(dl.x < 0.0 ? CLEAR_REACH.x : CLEAR_REACH.y, dl.y > 0.0 ? CLEAR_REACH.z : CLEAR_REACH.w);
        m *= 1.0 - CLEAR * (1.0 - smoothstep(0.55, 1.0, length(e)));
        acc = m + acc * (1.0 - m.a);
    }
    if (acc.a <= 0.0) return color;

    // Behind text: the more a pixel differs from the background, the more of
    // it shows through.
    float3 c = color.a > 0.0 ? color.rgb / color.a : color.rgb;
    float span = max(length(d.foreground.rgb - d.background.rgb), 0.05);
    float content = smoothstep(0.03, 0.3, length(c - d.background.rgb) / span);
    float k = OPACITY * (1.0 - TEXT_THROUGH * content);
    return acc * k + color * (1.0 - acc.a * k);
}
