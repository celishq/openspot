#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float skinHash21(float2 p) {
    float3 q = fract(float3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
static float skinVnoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(skinHash21(i), skinHash21(i + float2(1, 0)), f.x), mix(skinHash21(i + float2(0, 1)), skinHash21(i + float2(1, 1)), f.x), f.y);
}
static float skinSdf(float2 c, float2 b, float r) {
    float2 q = abs(c) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
constexpr sampler skinSampler(filter::linear, address::clamp_to_edge);
static float2 skinTile(float2 p, float2 origin, float2 zoom) {
    float2 uv = (p + origin) / (500.0 * abs(zoom));
    uv = zoom.x < 0.0 ? fract(uv) : 1.0 - abs(fract(uv * 0.5) * 2.0 - 1.0);
    return clamp(uv, 0.0006, 0.9994);
}
static half3 skinPicture(texture2d<half> t, float2 uv) { return t.sample(skinSampler, float2(uv.x, uv.y / 3.0)).rgb; }
static float3 skinMaps(texture2d<half> t, float2 uv) { return float3(t.sample(skinSampler, float2(uv.x, (1.0 + uv.y) / 3.0)).rgb); }
static half3 skinCalmed(texture2d<half> t, float2 uv) { return t.sample(skinSampler, float2(uv.x, (2.0 + uv.y) / 3.0)).rgb; }
static half3 skinShaded(half3 tone, texture2d<half> t, float2 uv, float strength, float mask, bool isSheet) {
    half3 soft = skinCalmed(t, uv);
    float light = dot(float3(soft), float3(0.3, 0.59, 0.11));
    if (strength < 0.0) {
        half3 calm = mix(tone, soft, 0.4h);
        half lift = half(saturate(((isSheet ? 0.84 : 0.86) - light) / max(1.0 - light, 0.02)));
        return mix(tone, calm + (1.0h - calm) * max(lift, 0.18h), half(-strength * mask));
    }
    half k = half(min(1.0, (isSheet ? 0.24 : 0.30) / max(light, 0.02)));
    half3 dark = mix(tone, soft, isSheet ? 0.45h : 0.2h) * k;
    half grey = dot(dark, half3(0.3, 0.59, 0.11));
    dark = max(mix(half3(grey), dark, 1.0h + 0.55h * (1.0h - k)), half3(0));
    return mix(tone, dark, half(strength * mask));
}
static float4 skinTouch(float2 p, float2 size, float2 cells, device const float *field, int count, thread float &open) {
    open = 0;
    int cols = int(cells.x), rows = int(cells.y);
    if (count < 2 * cols * rows || cols < 4) return float4(0);
    float2 u = clamp(p / size, 0.0, 1.0) * (cells - 1.0);
    float2 i = floor(u), t = u - i;
    float2 t2 = t * t, t3 = t2 * t;
    float2 w[4] = { (1.0 - 3.0 * t + 3.0 * t2 - t3) / 6.0, (4.0 - 6.0 * t2 + 3.0 * t3) / 6.0, (1.0 + 3.0 * t + 3.0 * t2 - 3.0 * t3) / 6.0, t3 / 6.0 };
    float2 g[4] = { (-1.0 + 2.0 * t - t2) * 0.5, (-4.0 * t + 3.0 * t2) * 0.5, (1.0 + 2.0 * t - 3.0 * t2) * 0.5, t2 * 0.5 };
    float4 out = 0;
    for (int y = 0; y < 4; y++) {
        int row = clamp(int(i.y) + y - 1, 0, rows - 1);
        for (int x = 0; x < 4; x++) {
            int at = 2 * (row * cols + clamp(int(i.x) + x - 1, 0, cols - 1));
            float a = field[at];
            out.x += a * w[x].x * w[y].y;
            out.y += field[at + 1] * w[x].x * w[y].y;
            out.z += a * g[x].x * w[y].y;
            out.w += a * w[x].x * g[y].y;
            open += field[at + 1] * w[x].x * g[y].y;
        }
    }
    out.zw *= (cells - 1.0) / size;
    open = out.z + open * (cells.y - 1.0) / size.y;
    return out;
}
static float skinAlong(float2 c, float2 b, float r, float2 n) {
    float ax = b.x - r, ay = b.y - r, arc = r * M_PI_2_F;
    bool corner = abs(c.x) > ax && abs(c.y) > ay;
    if (corner) {
        float2 o = float2(sign(c.x) * ax, sign(c.y) * ay);
        float2 v = c - o;
        if (c.x > 0 && c.y < 0) return ax + r * atan2(v.x, -v.y);
        if (c.x > 0) return ax + arc + 2 * ay + r * atan2(v.y, v.x);
        if (c.y > 0) return 3 * ax + 2 * arc + 2 * ay + r * atan2(-v.x, v.y);
        return 3 * ax + 3 * arc + 4 * ay + r * atan2(-v.y, -v.x);
    }
    if (n.y < -0.5) return c.x < 0 ? c.x + 4 * ax + 4 * ay + 4 * arc : c.x;
    if (n.x > 0.5) return ax + arc + (c.y + ay);
    if (n.y > 0.5) return ax + 2 * arc + 2 * ay + (ax - c.x);
    return 3 * ax + 3 * arc + 2 * ay + (ay - c.y);
}

static float skinSheetMask(float d, float2 c, float2 b) {
    float2 in = smoothstep(float2(0), min(b * 0.9, float2(90.0)), b - abs(c));
    return 0.62 * smoothstep(-8.0, 36.0, -d) + 0.38 * in.x * in.y;
}
static float skinWordsMask(float calm, float2 size, float2 c) {
    if (calm > 0.5 || size.y < 100.0) return 1.0;
    float2 icon = c + size * 0.5 - float2(29.0, 29.0);
    return max(smoothstep(-0.1, 0.75, c.y / (size.y * 0.5)), 0.75 * exp(-dot(icon, icon) / 900.0));
}

static float skinStrip(float x, float seed) {
    float i = floor(x), f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(skinHash21(float2(i, seed)), skinHash21(float2(i + 1.0, seed)), f);
}
static float2 skinRootOf(float2 p, float2 b, float r, float from, float to, float2 bend, float salt, float form, float2 origin, float2 seed2, float2 zoom, texture2d<half> art) {
    const int steps = 8;
    float h = (from - to) / steps, path = 0.0;
    float2 at = p;
    float2 n = float2(0, 1);
    for (int i = 0; i < steps; i++) {
        float2 c = at - b;
        const float e = 0.75;
        n = float2(skinSdf(c + float2(e, 0), b, r) - skinSdf(c - float2(e, 0), b, r), skinSdf(c + float2(0, e), b, r) - skinSdf(c - float2(0, e), b, r));
        n /= max(length(n), 1e-4);
        float2 lie = skinMaps(art, skinTile(at, origin, zoom)).xy * 2.0 - 1.0;
        float2 t = float2(-n.y, n.x);
        float turn = (skinVnoise((at + seed2) / 24.0 + salt) - 0.5) * mix(0.5, 1.1, smoothstep(0.35, 0.9, form));
        float lean = dot(lie, t) * smoothstep(0.05, 0.6, lie.y) * 0.5 * smoothstep(0.35, 0.95, form);
        float2 move = (n + t * clamp(lean + turn, -0.8, 0.8)) * h;
        float left = 1.0 - float(i) / steps;
        at -= move + t * dot(bend, t) * left * 0.34;
        path += length(move);
    }
    return float2(skinAlong(at - b, b, r, n), path);
}

struct SkinLock {
    float tall, bow;
};
static SkinLock skinLockAt(float s, float gap, float salt, float form) {
    float g = floor(s / gap);
    float roundness = mix(2.0, 1.0, smoothstep(0.2, 1.0, form)), bite = mix(0.66, 1.15, smoothstep(0.2, 1.0, form));
    float top = 0.0, all = 1e-12, bow = 0.0;
    for (int i = -2; i <= 2; i++) {
        float k = g + float(i);
        float h = skinHash21(float2(k, salt)), j = skinHash21(float2(k, salt + 31.0));
        float mid = (k + 0.5 + (j - 0.5) * 0.5) * gap;
        float half1 = gap * (0.50 + 0.34 * h);
        float u = abs(s - mid) / half1;
        if (u >= 1.0) continue;
        float up = (0.30 + 0.70 * h) * pow(1.0 - pow(u, roundness), bite);
        float w = up * up;
        w *= w;
        top += w * w;
        w *= w * up;
        float way = (s - mid) / half1;
        bow += way * way * w;
        all += w;
    }
    return { pow(top, 0.125), bow / all };
}
struct SkinEdgePattern {
    SkinLock lock;
    float4 strips;
};
static SkinEdgePattern skinEdgeAt(float s, float shift, float gap, float density, float depth, float seed, float form) {
    s += shift;
    SkinEdgePattern out;
    out.lock = skinLockAt(s, gap, seed, form);
    out.strips = float4(skinStrip(s * density / 7.5, seed), skinStrip(s * density / 2.6, seed + 5.0), skinStrip(s * density / 0.85, seed + 9.0), skinStrip(s * density / 0.5 + depth * 0.02, seed + 13.0));
    return out;
}
static SkinEdgePattern skinEdgeRound(float s, float around, float shift, float gap, float density, float depth, float seed, float form) {
    SkinEdgePattern here = skinEdgeAt(s, shift, gap, density, depth, seed, form);
    float join = min(gap * 1.5, around * 0.2);
    float from = s < 0.0 ? s + around : s;
    if (from >= join) return here;
    SkinEdgePattern there = skinEdgeAt(from + around, shift, gap, density, depth, seed, form);
    float k = smoothstep(0.0, join, from);
    here.lock.tall = mix(there.lock.tall, here.lock.tall, k);
    here.lock.bow = mix(there.lock.bow, here.lock.bow, k);
    here.strips = mix(there.strips, here.strips, k);
    return here;
}
[[ stitchable ]] half4 skinSoft(float2 position, half4 base, float2 size, float2 bleed, float radius, float2 origin, float2 grain,
                           float2 pointer, float reach, float2 push, float press,
                           float len, float density, float soft, float veil, float calm, float2 live, float2 tint, float2 zoom, float2 cells, device const float *field, int count, texture2d<half> art) {
    float2 p = position - bleed;
    float2 b = size * 0.5, c = p - b;
    float r = min(radius, min(b.x, b.y));
    float d = skinSdf(c, b, r);
    float deep = -len * 0.9;
    if (d > len * 2.5 + 6.0) return half4(0);

    float open;
    float2 bend = skinTouch(p, size, cells, field, count, open).xy;
    float2 away = p - pointer;
    press *= exp(-dot(away, away) / 900.0);

    float2 uv = skinTile(p, origin, zoom);
    float rise = skinMaps(art, uv).z;
    float2 lay = normalize(skinMaps(art, uv).xy * 2.0 - 1.0 + 1e-4), side = float2(-lay.y, lay.x);
    float none;
    float firm = 1.0 - push.x;
    float cross = dot(bend, side);
    if (firm > 0.02 && dot(bend, bend) > 0.0004) {
        cross = 0.4 * cross + 0.3 * dot(skinTouch(p + lay * 11.0, size, cells, field, count, none).xy, side) + 0.3 * dot(skinTouch(p - lay * 11.0, size, cells, field, count, none).xy, side);
        cross = mix(cross, 2.6 * tanh(cross * 0.42 / 2.6), firm);
    }
    float slide = dot(bend, lay);
    float against = saturate(-slide / 5.0) * firm;
    float2 both = side * (cross + (skinVnoise((p + grain) / 9.0) - 0.5) * 2.2 * against);
    float2 high = skinTile(p - both - lay * slide * mix(1.10, 1.0, push.x), origin, zoom), low = skinTile(p - both - lay * slide * mix(0.35, 0.9, push.x), origin, zoom);
    float over = smoothstep(0.36, 0.64, skinMaps(art, high).z);
    half3 tone = mix(skinPicture(art, low), skinPicture(art, high), half(over));
    half moved = half(saturate(abs(slide) / 3.0) * firm);
    tone *= 1.0h - 0.035h * moved;
    tone *= half(1.0 - 0.03 * press);
    float words = skinWordsMask(calm, size, c);
    tone = skinShaded(tone, art, uv, veil, calm > 0.5 ? skinSheetMask(d + (rise - 0.5) * 8.0, c, b) : words * smoothstep(0.0, 34.0, -d - (rise - 0.5) * 22.0), calm > 0.5);

    half3 ink = tone;
    float cover = 1.0;
    if (d > deep) {
        float form = tint.y;
        float hairy = smoothstep(0.15, 0.9, form), cloudy = 1.0 - smoothstep(0.1, 0.8, form);
        float squash = 1.0 - 0.3 * press, gap = (3.0 + len * 1.15) / density;
        float edge = smoothstep(deep, len * 0.5, d);
        cover = 1.0 - smoothstep(deep, deep * 0.2, d);
        ink = tone * half(cover);
        float around = 4.0 * (b.x + b.y - 2.0 * r) + 2.0 * M_PI_F * r;
        for (int layer = 0; layer < 3; layer++) {
            float seed = layer * 17.0 + 3.0;
            float2 at = skinRootOf(p, b, r, d, deep, bend, seed, form, origin, grain, zoom, art);
            SkinEdgePattern pattern = skinEdgeRound(at.x, around, grain.x * 3.0 + layer * gap * 0.41, gap, density, at.y, seed, form);
            SkinLock one = pattern.lock;
            float lock = pattern.strips.x, wisp = pattern.strips.y, hair = pattern.strips.z, fine = pattern.strips.w;
            float tuft = 0.42 + one.tall * (1.62 - 0.38 * layer);
            float strands = (0.62 + 0.42 * lock + 0.30 * wisp + 0.95 * hair * hair + 0.45 * fine * fine) * (0.88 + 0.12 * layer);
            float frayed = tuft * (1.0 - 0.45 * hairy * (1.0 - hair));
            float full = len * mix(frayed, strands, hairy) * squash;
            float haze = ((skinVnoise((p + grain) / 6.0 + seed) - 0.5) * 0.32 + (skinVnoise((p + grain) / 2.4) - 0.5) * 0.16) * len * cloudy;
            float inner = mix(mix(0.9, 2.2, hairy), 1.0 + len * 0.42, cloudy), outer = mix(0.4, 0.8 + len * 0.10, cloudy);
            float blur = clamp(0.6 * (abs(dfdx(full)) + abs(dfdy(full)) + abs(dfdx(at.y)) + abs(dfdy(at.y))) - 0.3, 0.0, len * 0.5);
            float a = smoothstep(full + outer + blur, full - inner - blur, at.y + haze);
            float tipness = saturate(at.y / max(full, 1.0));
            half3 asHair = tone * half(1.0 + edge * ((hair - 0.5) * 0.30 + (wisp - 0.5) * 0.22 + 0.12 * tipness * tipness - 0.10 * (1.0 - tipness)));
            float side = 1.0 - 0.22 * one.bow - 0.10 * (1.0 - tipness);
            half3 asLock = tone * half(mix(1.0, side, edge * (1.0 - 0.55 * cloudy)));
            half3 look = mix(asLock, asHair, half(hairy)) * half(1.0 - mix(0.08 * (1.0 - 0.6 * cloudy), 0.05, hairy) * layer * edge);
            ink += half((1.0 - cover) * a) * look;
            cover += (1.0 - cover) * a;
            if (cover > 0.985) break;
        }
        float under = 1.0 - smoothstep(-len * 0.25, len * 0.25, d);
        ink += half((1.0 - cover) * under) * tone;
        cover += (1.0 - cover) * under;
    }
    half grey = dot(ink, half3(0.3, 0.59, 0.11));
    ink = clamp(mix(half3(grey), ink, half(tint.x)), half3(0), half3(cover));
    return half4(ink, half(cover)) * base.a;
}
[[ stitchable ]] half4 skinHard(float2 position, half4 base, float2 size, float2 bleed, float radius, float2 origin, float2 grain,
                            float2 pointer, float reach, float2 push, float press,
                            float chips, float relief, float soft, float veil, float calm, float2 live, float2 tint, float2 zoom, float2 cells, device const float *field, int count, texture2d<half> art) {
    float thick = 4.5 * (1.0 - 0.7 * press);
    float2 p = position - bleed - float2(0, 4.5 - thick);
    float2 b = size * 0.5, c = p - b;
    float r = min(radius, min(b.x, b.y));
    float2 q = p + grain;
    float d = skinSdf(c, b, r);
    if (d > thick + 2.0) return half4(0);
    float2 lie = normalize(skinMaps(art, skinTile(p, origin, zoom)).xy * 2.0 - 1.0 + 1e-4);
    float scoop = 99.0, size1 = 1.0;
    float2 dip = 0;
    if (chips > 0.05 && d > -34.0) {
        float cell = 19.0;
        float2 g = floor(q / cell);
        for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
            float2 k = g + float2(x, y);
            float h = skinHash21(k + 5.0);
            if (h > 0.34 + 0.05 * chips) continue;
            float2 mid = (k + float2(skinHash21(k + 11.0), skinHash21(k + 23.0))) * cell - grain;
            float big = chips * (0.5 + 1.1 * skinHash21(k + 41.0) * skinHash21(k + 43.0));
            float away = skinSdf(mid - b, b, r);
            if (away < -big * 0.35 || away > big * 0.75) continue;
            float2 v = p - mid;
            float u = dot(v, lie), w = dot(v, float2(-lie.y, lie.x));
            float2 bent = float2(u / (1.0 + 2.0 * tint.y), w * (1.0 + 0.35 * tint.y));
            float facet = 1.0 + 0.16 * sin(atan2(bent.y, bent.x) * 5.0 + h * 40.0);
            float far = length(bent) * facet - big;
            if (far < scoop) { scoop = far; size1 = big; dip = bent.x * lie + bent.y * float2(-lie.y, lie.x); }
        }
    }
    float grit = (skinVnoise(q / 1.7) - 0.5) * (0.5 + 0.10 * chips) + (skinVnoise(q / 5.0 + 3.0) - 0.5) * (0.4 + 0.14 * chips);
    float struck = saturate(-(scoop + grit * 0.6) / max(size1 * 0.5, 0.6));
    float cut = max(d + abs(grit) * 0.6 + 0.2, -(scoop + grit * 0.6) - size1 * 0.42);
    float chip = cut - d;
    const float e = 0.75;
    float2 n = float2(skinSdf(c + float2(e, 0), b, r) - skinSdf(c - float2(e, 0), b, r), skinSdf(c + float2(0, e), b, r) - skinSdf(c - float2(0, e), b, r));
    n /= max(length(n), 1e-4);

    float face = smoothstep(0.55, -0.55, cut);
    float2 up = c - float2(0, thick);
    float side = smoothstep(0.55, -0.55, skinSdf(up, b, r) + chip);

    float2 uv = skinTile(p, origin, zoom);
    float step = 1.2;
    float gx = skinMaps(art, skinTile(p + float2(step, 0), origin, zoom)).z - skinMaps(art, skinTile(p - float2(step, 0), origin, zoom)).z;
    float gy = skinMaps(art, skinTile(p + float2(0, step), origin, zoom)).z - skinMaps(art, skinTile(p - float2(0, step), origin, zoom)).z;
    float lip = saturate(1.0 + cut / 4.5);
    float rough = (skinVnoise(q / 2.2) - 0.5) * 0.6 * lip;
    float3 normal = normalize(float3(live - float2(gx, gy) * relief * 2.6 + n * lip * lip * 1.1 + rough - (struck > 0.0 ? normalize(dip + 1e-4) * smoothstep(0.0, 0.35, struck) * 0.95 : float2(0)), 1.0));
    float3 sun = normalize(float3(-0.45, -0.75, 0.85));
    float high = 12.0 + 38.0 * soft;
    float3 hand = normalize(float3(pointer - p, high));
    float far = length(pointer - p);
    float glow = reach * min(soft, 1.8) * high * high / (far * far + high * high);
    float lit = mix(1.0, saturate(dot(normal, sun)) / sun.z, 0.8);
    lit += glow * (0.5 * saturate(dot(normal, hand)) - 0.12);
    float shine = pow(saturate(dot(normalize(sun + float3(0, 0, 1)), normal)), 40.0) * 0.06 * relief + glow * pow(saturate(dot(normalize(hand + float3(0, 0, 1)), normal)), 30.0) * 0.22;
    half3 tone = skinPicture(art, uv) * half(lit * (1.0 - 0.10 * press)) + half3(half(shine));
    float inside = smoothstep(0.0, 34.0, -d);
    tone = skinShaded(tone, art, uv, veil, calm > 0.5 ? skinSheetMask(d, c, b) : skinWordsMask(calm, size, c) * inside, calm > 0.5);

    tone *= half(1.0 - 0.20 * smoothstep(0.0, 0.5, struck));
    half3 wall = skinPicture(art, skinTile(p * float2(1, 0.5), origin, zoom)) * half(0.34 + 0.12 * skinVnoise(q / float2(2.0, 5.0)));
    half3 ink = tone * half(face) + wall * half((1.0 - face) * side);
    float cover = face + (1.0 - face) * side;
    half grey = dot(ink, half3(0.3, 0.59, 0.11));
    ink = clamp(mix(half3(grey), ink, half(tint.x)), half3(0), half3(cover));
    return half4(ink, half(cover)) * base.a;
}
[[ stitchable ]] half4 skinFlat(float2 position, half4 base, float2 size, float2 bleed, float radius, float2 origin, float2 grain,
                            float2 pointer, float reach, float2 push, float press,
                            float one, float two, float soft, float veil, float calm, float2 live, float2 tint, float2 zoom, float2 cells, device const float *field, int count, texture2d<half> art) {
    float2 p = position - bleed;
    float2 b = size * 0.5, c = p - b;
    float d = skinSdf(c, b, min(radius, min(b.x, b.y)));
    if (d > 1.0) return half4(0);
    float2 uv = skinTile(p, origin, zoom);
    half3 tone = skinPicture(art, uv) * half(1.0 - 0.14 * press);
    tone = skinShaded(tone, art, uv, veil, skinWordsMask(calm, size, c), calm > 0.5);
    tone += half3(half(0.10 * smoothstep(-1.4, -0.2, d) * smoothstep(0.2, 1.0, -c.y / b.y)));
    half cover = half(smoothstep(0.5, -0.5, d));
    half grey = dot(tone, half3(0.3, 0.59, 0.11));
    return half4(clamp(mix(half3(grey), tone, half(tint.x)), half3(0), half3(1)) * cover, cover) * base.a;
}

static float skinSwell(float2 q, float t) {
    float2 w = q + 9.0 * float2(skinVnoise(q / 23.0 + float2(t * 0.11, 0.0)), skinVnoise(q / 23.0 + float2(31.0, t * -0.08)));
    return 0.5 * skinVnoise((w + t * float2(5.0, 3.0)) / 15.0) + 0.28 * skinVnoise((w + t * float2(-4.0, 6.0)) / 7.0 + 13.0);
}
[[ stitchable ]] half4 skinLiquid(float2 position, half4 base, float2 size, float2 bleed, float radius, float2 origin, float2 grain,
                              float2 pointer, float reach, float2 drift, float press,
                              float waves, float rim, float soft, float veil, float calm, float2 live, float2 tint, float2 zoom, float2 cells, device const float *field, int count, texture2d<half> art) {
    float2 p = position - bleed;
    float2 b = size * 0.5, c = p - b;
    float r = min(radius, min(b.x, b.y));
    float2 q = p + grain;
    float open;
    float4 wave = skinTouch(p, size, cells, field, count, open);
    float ring = wave.x * 2.0;
    float t = drift.y;
    float lobes = (skinVnoise(q / 30.0 + 3.0 + float2(t * 0.05, t * -0.04)) - 0.5) * 1.0 + (skinVnoise(q / 13.0 + 9.0 + float2(t * -0.07, t * 0.06)) - 0.5) * 0.35;
    float d = skinSdf(c, b, r) - lobes * waves * 0.55 - ring;
    if (d > 1.0) return half4(0);
    const float e = 0.75;
    float2 n = float2(skinSdf(c + float2(e, 0), b, r) - skinSdf(c - float2(e, 0), b, r), skinSdf(c + float2(0, e), b, r) - skinSdf(c - float2(0, e), b, r));
    n /= max(length(n), 1e-4);

    const float g = 1.0;
    float2 slope = float2(skinSwell(q + float2(g, 0), t) - skinSwell(q - float2(g, 0), t), skinSwell(q + float2(0, g), t) - skinSwell(q - float2(0, g), t)) * waves;
    float2 made = wave.zw * 3.4;
    slope += made * 9.0;
    float lip = saturate(1.0 + d / 13.0);
    float bulge = lip * lip * lip;
    float2 lens = slope * 5.0 - n * bulge * 15.0 * rim;
    float2 uv = skinTile(p - lens, origin, zoom);
    half3 tone = skinPicture(art, uv);
    tone *= half(1.0 + clamp(dot(made, float2(-0.5, -0.85)) * 0.9 + wave.x * 0.10, -0.32, 0.45));
    float3 normal = normalize(float3(slope * 0.5 + n * bulge * 1.7 * rim, 1.0));
    float3 sun = normalize(float3(-0.5, -0.8, 0.55));
    float facing = dot(normal, sun);
    tone *= half(1.0 - 0.34 * bulge * rim * smoothstep(0.2, -0.6, facing) + 0.12 * (facing - sun.z));
    tone = skinShaded(tone, art, uv, veil, calm > 0.5 ? skinSheetMask(d, c, b) : skinWordsMask(calm, size, c) * smoothstep(0.0, 16.0, -d), calm > 0.5);
    float glint = pow(saturate(dot(normalize(sun + float3(0, 0, 1)), normal)), 60.0);
    glint *= smoothstep(0.25, 0.6, skinVnoise(q / 21.0 + 5.0 + float2(t * 0.09, t * -0.06))) * smoothstep(0.0, 1.0, lip * 1.4);
    float sparkle = pow(saturate(dot(normalize(sun + float3(0, 0, 1)), normal)), 160.0) * smoothstep(0.62, 0.8, skinVnoise(q / 9.0 + float2(t * 0.35, t * 0.27) + 17.0) * skinVnoise(q / 13.0 - float2(t * 0.21, t * -0.3) + 3.0) * 1.6);
    glint += sparkle * 2.2 * step(0.001, t);
    glint += 0.5 * pow(saturate(dot(normalize(sun + float3(0, 0, 1)), normalize(float3(made * 3.0, 1.0)))), 24.0) * smoothstep(0.01, 0.06, length(made)) / max(rim, 0.3);
    tone += half3(half(glint * 0.75 * rim));
    tone += half3(half(0.22 * rim * smoothstep(-2.2, -0.6, d) * smoothstep(0.1, 0.9, dot(n, float2(0.5, 0.8)))));
    half cover = half(smoothstep(0.5, -0.5, d));
    half grey = dot(tone, half3(0.3, 0.59, 0.11));
    return half4(clamp(mix(half3(grey), tone, half(tint.x)), half3(0), half3(1)) * cover, cover) * base.a;
}
[[ stitchable ]] float2 skinUnder(float2 position, float t, float waves) {
    const float g = 1.0;
    float2 slope = float2(skinSwell(position + float2(g, 0), t) - skinSwell(position - float2(g, 0), t), skinSwell(position + float2(0, g), t) - skinSwell(position - float2(0, g), t)) * waves;
    return position - slope * 5.0;
}
