// Regular polygons or disks in a regular polygon or a disk on the surface of constant curvature
// CURV: the dynamics of harden.wgsl, in one set of formulas for every curvature.
//
// A piece's place is an isometry g = (w, a, b, z) = T(D, dir) R(turn): with c, s the curved cosine
// and sine of D / 2, w = c cos(turn / 2), z = c sin(turn / 2), and (a, b) is s dir turned back by
// turn / 2. They multiply like quaternions whose first two units have the square -CURV. A point is
// v = (cs D, sn D dir), a line at distance h with the normal angle t is n = (-sn h, cs h cos t,
// cs h sin t), and n . v is the curved sine of the point's distance beyond the line.
//
// The soft shapes: the gap of two pieces goes from that of their inscribed disks to that of the
// polygons, in the share `hard`.
//
// WHOLE: the pieces lie on a whole sphere, without a container, and the size is its radius. Then
// CURV and the pieces' numbers change with it; places keep (a, b) per unit of the radius, so that
// the pieces stay where they are on the sphere while it shrinks.
//
// LISTS: with many pieces each keeps a list of up to K others near it, made again when it may lack
// one, as in harden.wgsl.
//
// Written by curved.rs: WHOLE, LISTS, K, N, M, P, G, TMOST (largest container; the smallest sphere), CAP,
// SIZE_RATE; and as constants, or as variables on a whole sphere: CURV, ROOT = sqrt |CURV|, CSR,
// SNR, R1 (the circumradius with its curved cosine and sine), CSI, SNI, I1 (the inradius)

const PI = 3.14159265358979;
const STEP = 2.0 * PI / f32(max(N, 1u));
const WALL_STEP = 2.0 * PI / f32(max(M, 1u));
const NORMAL0 = PI / 2.0 + 0.5 * STEP;
const MOMENTUM = 0.85;
const POSE_RATE = 0.04;
const TURN_CAP = 0.03;
const FORCE_ONE = 4194304.0;
// per piece g and its velocity along its own axes, then the container's apothem or radius and its velocity
const STRIDE = 7u * P + 2u;

struct Run {
    first: u32,
    count: u32,
    compress: u32,
    morph: u32,
    settle: u32,
    seed: u32,
    pressure: f32,
    noise: f32,
    hold: u32,
}

var<immediate> run: Run;
@group(0) @binding(0) var<storage, read_write> state: array<f32>;
var<workgroup> places: array<vec4f, 2u * G * P>;
var<workgroup> forces: array<atomic<u32>, 3u * G>;
var<workgroup> lists: array<u32, select(1u, G * P * (K / 2u), LISTS)>;
var<workgroup> stale: array<atomic<u32>, 3u * G>;

fn pcg4d(seed: vec4u) -> vec4u {
    var v = seed * 1664525u + 1013904223u;
    v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
    v ^= v >> vec4u(16u);
    v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
    return v;
}
fn normals(a: u32, b: u32, step: u32) -> vec3f {
    let h = vec4f(pcg4d(vec4u(a, b, step, run.seed)));
    let u = (h.xy + 1.0) * 2.3283064e-10;
    let r = sqrt(-2.0 * log(min(u, vec2f(1.0))));
    let t = 2.0 * PI * 2.3283064e-10 * h.zw;
    return vec3f(r.x * cos(t.x), r.x * sin(t.x), r.y * cos(t.y));
}

fn unit(t: f32) -> vec2f { return vec2f(cos(t), sin(t)); }
fn fold(t: f32, step: f32) -> f32 { return t - step * round(t / step); }

// the curved sine, cosine and inverse sine; near 0 by their series, which the library's lose
fn sn(x: f32) -> f32 {
    let t = CURV * x * x;
    if abs(t) < 0.05 { return x * (1.0 - t / 6.0 * (1.0 - t / 20.0)); }
    if CURV > 0.0 { return sin(ROOT * x) / ROOT; }
    return sinh(ROOT * x) / ROOT;
}
fn cs(x: f32) -> f32 {
    let t = CURV * x * x;
    if abs(t) < 0.05 { return 1.0 - 0.5 * t * (1.0 - t / 12.0 * (1.0 - t / 30.0)); }
    if CURV > 0.0 { return cos(ROOT * x); }
    return cosh(ROOT * x);
}
fn asn(y: f32) -> f32 {
    let q = CURV * y * y;
    if abs(q) < 0.05 { return y * (1.0 + q / 6.0 * (1.0 + q * 0.45 * (1.0 + q * 0.5952))); }
    if CURV > 0.0 { return asin(clamp(ROOT * y, -1.0, 1.0)) / ROOT; }
    return sign(y) * log(ROOT * abs(y) + sqrt(1.0 - q)) / ROOT;
}

fn mul(p: vec4f, q: vec4f) -> vec4f {
    return vec4f(
        p.x * q.x - CURV * (p.y * q.y + p.z * q.z) - p.w * q.w,
        p.x * q.y + p.y * q.x + p.z * q.w - p.w * q.z,
        p.x * q.z + p.z * q.x - p.y * q.w + p.w * q.y,
        p.x * q.w + p.w * q.x + CURV * (p.y * q.z - p.z * q.y));
}
fn inverse(g: vec4f) -> vec4f { return vec4f(g.x, -g.yzw); }
// sine of half the distance, along its direction
fn way(g: vec4f) -> vec2f {
    return vec2f(g.x * g.y - g.w * g.z, g.x * g.z + g.w * g.y) / sqrt(g.x * g.x + g.w * g.w);
}

// the isometry as a matrix on points
fn matrix(g: vec4f) -> mat3x3f {
    let c2 = g.x * g.x + g.w * g.w;
    let c = sqrt(c2);
    let p = way(g);
    let turn = vec2f(g.x * g.x - g.w * g.w, 2.0 * g.x * g.w) / c2;
    let x = vec3f(-2.0 * CURV * c * p.x, 1.0 - 2.0 * CURV * p.x * p.x, -2.0 * CURV * p.x * p.y);
    let y = vec3f(-2.0 * CURV * c * p.y, -2.0 * CURV * p.x * p.y, 1.0 - 2.0 * CURV * p.y * p.y);
    return mat3x3f(vec3f(1.0 - 2.0 * CURV * dot(p, p), 2.0 * c * p), turn.x * x + turn.y * y, turn.x * y - turn.y * x);
}

// what n . v gains when v moves along, across, and turns about, the axes of its frame
fn twist(n: vec3f, v: vec3f) -> vec3f {
    return vec3f(n.y * v.x - CURV * n.x * v.y, n.z * v.x - CURV * n.x * v.z, n.z * v.y - n.y * v.z);
}

struct Gap { gap: f32, a: vec3f, b: vec3f }

// the gap from a's edge that faces b to b's vertex nearest it, with its gradients in each piece's frame
fn edge(rel: vec4f) -> Gap {
    let p = way(rel);
    let psi = atan2(p.y, p.x);
    let na = vec3f(-SNI, CSI * unit(psi - fold(psi - NORMAL0, STEP)));
    let m = matrix(rel);
    let nb = na * m;
    let d = atan2(-nb.z, -nb.y);
    let vb = vec3f(CSR, SNR * unit(d - fold(d - PI / 2.0, STEP)));
    let gap = asn(dot(nb, vb));
    let c = 1.0 / max(cs(gap), 1e-3);
    return Gap(gap, -c * twist(na, m * vb), c * twist(nb, vb));
}

@compute @workgroup_size(G * P)
fn main(@builtin(local_invocation_index) local: u32, @builtin(workgroup_id) group: vec3u) {
    let g_ = local / P;
    let i = local % P;
    let replica = group.x * G + g_;
    let base = replica * STRIDE;
    let at = base + 7u * i;
    let tail = base + 7u * P;
    var g = vec4f(state[at], state[at + 1u], state[at + 2u], state[at + 3u]);
    var speed = vec3f(state[at + 4u], state[at + 5u], state[at + 6u]);
    var size = state[tail];
    var size_speed = state[tail + 1u];
    var half = 0u;
    var slot = 0u;
    on_sphere(size);
    places[local] = g * vec4f(1.0, vec2f(select(1.0, 1.0 / size, WHOLE)), 1.0);
    var rebuild = true;
    var listed = 0u;
    var list_reach = 0.0;
    var moved = 0.0;
    for (var k = i; k < 3u; k += P) { atomicStore(&forces[k * G + g_], 0u); atomicStore(&stale[k * G + g_], 0u); }
    workgroupBarrier();

    for (var step = run.first; step < run.first + run.count; step++) {
        var pressure = run.pressure;
        var sigma = 0.0;
        var hard = 0.0;
        if step < run.compress {
            pressure *= 3.0;
            sigma = 0.015 * run.noise * (1.0 - f32(step) / f32(run.compress));
        } else if step < run.compress + run.morph {
            let done = f32(step - run.compress) / f32(run.morph);
            sigma = 0.004 * run.noise * (1.0 - done);
            hard = select(1.0, done, run.compress > 0u);
        } else {
            pressure *= pow(10.0, -4.0 * f32(step - run.compress - run.morph) / f32(run.settle));
            hard = 1.0;
        }
        if N == 0u { hard = 0.0; }
        let old = half * G * P + g_ * P;
        let back = inverse(g);
        let wide = vec4f(1.0, vec2f(select(1.0, size, WHOLE)), 1.0);
        var force = 0.0;
        var pull = vec3f(0.0);
        let round = select(I1, R1, hard > 0.0);
        let reach = sn(round);
        if LISTS && rebuild {
            moved = 0.0;
            // a list that overflows is made again without skin: it holds for this step only
            for (var skin = min(0.15 * R1 + 25.0 * sigma, 1.5 * R1); ; skin = 0.0) {
                list_reach = 2.0 * round + skin;
                let wide_reach = sn(0.5 * list_reach);
                listed = 0u;
                var full = false;
                for (var j = 0u; j < P; j++) {
                    if j == i { continue; }
                    let o = places[old + j] * wide;
                    let near = vec2f(back.x * o.y + back.y * o.x + back.z * o.w - back.w * o.z, back.x * o.z + back.z * o.x - back.y * o.w + back.w * o.y);
                    if dot(near, near) < wide_reach * wide_reach {
                        if listed == K { full = true; break; }
                        let word = local * (K / 2u) + listed / 2u;
                        if listed % 2u == 0u { lists[word] = j; } else { lists[word] |= j << 16u; }
                        listed++;
                    }
                }
                if !full || skin == 0.0 { break; }
            }
        }
        for (var at_ = 0u; at_ < select(P, listed, LISTS); at_++) {
            var j = at_;
            if LISTS { j = (lists[local * (K / 2u) + at_ / 2u] >> (16u * (at_ % 2u))) & 0xffffu; }
            if j == i { continue; }
            let o = places[old + j] * wide;
            // the part of the relative place that says how far
            let near = vec2f(back.x * o.y + back.y * o.x + back.z * o.w - back.w * o.z, back.x * o.z + back.z * o.x - back.y * o.w + back.w * o.y);
            let s2 = dot(near, near);
            if s2 >= reach * reach { continue; }
            let rel = mul(back, o);
            let s = sqrt(max(s2, 1e-14));
            let apart = 2.0 * asn(s) - 2.0 * I1;
            var gap = apart;
            var away = vec3f(-way(rel) / s, 0.0);
            if hard > 0.0 {
                // both see the pair from the lower number, and see the same
                let lower = i < j;
                let r = select(inverse(rel), rel, lower);
                var one = edge(r);
                let two = edge(inverse(r));
                if two.gap > one.gap { one = Gap(two.gap, two.b, two.a); }
                gap = mix(apart, one.gap, hard);
                away = mix(away, select(one.b, one.a, lower), hard);
            }
            if gap < 0.0 {
                pull += 2.0 * gap * away;
                // the sphere growing takes the two apart as far as they are; each counts a half
                if WHOLE { force -= gap * (apart + 2.0 * I1) / size; }
            }
        }

        // the walls, as lines in the piece's frame
        let m = matrix(g);
        let far = way(g);
        let centred = 2.0 * asn(length(far));
        if !WHOLE && centred + select(I1, R1, hard > 0.0) > size {
            let psi = atan2(far.y, far.x);
            if M == 0u {
                let out = way(back);
                let first = atan2(-out.y, -out.x);
                let deep = centred + I1 - size;
                for (var k = 0u; k < select(1u, min(3u, N), hard > 0.5); k++) {
                    var v = vec3f(1.0, 0.0, 0.0);
                    var depth = deep;
                    var slope = vec3f(-out / max(length(out), 1e-7), 0.0);
                    if hard > 0.0 {
                        let turn = (f32(k) - 3.0 * floor(f32(k) / 2.0)) * STEP;
                        v = vec3f(CSR, SNR * unit(first - fold(first - PI / 2.0, STEP) + turn));
                        let w = m * v;
                        let l = max(length(w.yz), 1e-7);
                        let d = asn(l);
                        depth = mix(deep, d - size, hard);
                        slope = mix(slope, twist(vec3f(-l, w.x * w.yz / l) * m, v), hard);
                    }
                    if depth <= 0.0 { continue; }
                    pull += 2.0 * depth * slope;
                    force += 2.0 * depth;
                }
            } else {
                let offset = fold(psi + PI / 2.0, WALL_STEP);
                let sh = sn(size);
                let ch = cs(size);
                for (var side = 0u; side < 2u; side++) {
                    for (var j = side; j <= (M - side) / 2u; j++) {
                        let u = unit(psi - offset + select(-1.0, 1.0, side == 0u) * f32(j) * WALL_STEP);
                        let n = vec3f(-sh, ch * u) * m;
                        let centre = asn(n.x);
                        if centre + select(I1, R1, hard > 0.0) <= 0.0 { break; }
                        let first = atan2(n.z, n.y);
                        for (var k = 0u; k < select(1u, min(3u, N), hard > 0.5); k++) {
                            var v = vec3f(1.0, 0.0, 0.0);
                            var depth = centre + I1;
                            var slope = twist(n, v) / max(cs(centre), 1e-3);
                            if hard > 0.0 {
                                let turn = (f32(k) - 3.0 * floor(f32(k) / 2.0)) * STEP;
                                v = vec3f(CSR, SNR * unit(first - fold(first - PI / 2.0, STEP) + turn));
                                let d = asn(dot(n, v));
                                depth = mix(depth, d, hard);
                                slope = mix(slope, twist(n, v) / max(cs(d), 1e-3), hard);
                            }
                            if depth <= 0.0 { continue; }
                            pull += 2.0 * depth * slope;
                            let w = m * v;
                            force += 2.0 * depth * clamp(ch * w.x + CURV * sh * dot(u, w.yz), 0.0, 20.0);
                        }
                    }
                }
            }
        }
        if force > 0.0 { atomicAdd(&forces[slot * G + g_], u32(min(force * FORCE_ONE, 4.0e7))); }
        if hard == 0.0 { pull.z = 0.0; }

        speed = MOMENTUM * speed - POSE_RATE * pull;
        let l = length(speed.xy);
        if l > CAP { speed = vec3f(speed.xy * (CAP / l), speed.z); }
        speed.z = clamp(speed.z, -TURN_CAP, TURN_CAP);
        var by = speed;
        if sigma > 0.0 { by += sigma * normals(replica, i, step) * vec3f(1.0, 1.0, select(1.5 / (2.0 * I1), 0.0, N == 0u)); }
        g = mul(g, vec4f(1.0, 0.5 * by));
        g /= sqrt(max(g.x * g.x + g.w * g.w + CURV * dot(g.yz, g.yz), 1e-9));
        if LISTS {
            // the list holds while no two pieces can have met that it does not name; the pieces also
            // grow from their inscribed disks when they start to harden
            moved += length(by.xy) + select(0.0, abs(size_speed) * list_reach / size, WHOLE);
            let soon = select(I1, R1, N > 0u && step + 1u >= run.compress);
            if 2.0 * moved + 2.0 * soon > list_reach { atomicStore(&stale[slot * G + g_], 1u); }
        }
        half = 1u - half;
        places[half * G * P + local] = g * vec4f(1.0, vec2f(select(1.0, 1.0 / size, WHOLE)), 1.0);
        workgroupBarrier();

        rebuild = atomicLoad(&stale[slot * G + g_]) != 0u;
        let total = f32(atomicLoad(&forces[slot * G + g_])) / FORCE_ONE;
        size_speed = clamp(MOMENTUM * size_speed - SIZE_RATE * (pressure - total), -CAP, CAP);
        if step < run.hold { size_speed = 0.0; }
        let before = size;
        if WHOLE {
            size = max(size + size_speed, TMOST);
            g = vec4f(g.x, g.yz * (size / before), g.w);
            on_sphere(size);
        } else { size = clamp(size + size_speed, 0.01, TMOST); }
        if i == 0u { atomicStore(&forces[((slot + 2u) % 3u) * G + g_], 0u); atomicStore(&stale[((slot + 2u) % 3u) * G + g_], 0u); }
        slot = (slot + 1u) % 3u;
    }

    state[at] = g.x; state[at + 1u] = g.y; state[at + 2u] = g.z; state[at + 3u] = g.w;
    state[at + 4u] = speed.x; state[at + 5u] = speed.y; state[at + 6u] = speed.z;
    if i == 0u { state[tail] = size; state[tail + 1u] = size_speed; }
}
