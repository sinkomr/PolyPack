// Equal convex solids in a convex solid or a ball, from balls to their true shapes: many
// independent runs of the soft-to-rigid dynamics of polyhedra/src/sim.rs. A piece of softness r is
// the solid scaled by 1 - 2r and dilated by a ball of radius r (the solid's inradius is 1/2).
// Where sim.rs finds the depth of two pieces by separating axes, this shader finds the distance of
// their cores by GJK, from the direction found the step before (which is all there is to go by
// while two cores overlap); a little softness is kept to the end, so that the cores stay apart.
//
// Written by solids.rs: P, G, NV (vertices), F (container facets; 0: a ball), CIRC (circumradius), UNIT and INNER as in balls.wgsl, SIZE_RATE, LEAST (the last softness)

const PI = 3.14159265358979;
const POSE_RATE = 0.04;
const TURN_RATE = 0.04;
const MOMENTUM = 0.85;
const CAP = 0.03;
const FORCE_ONE = 4194304.0;
// floats of a replica: per piece x, y, z, quaternion, velocity, turn; then the size variable and
// its velocity; then for every ordered pair the direction from one core to the other, packed
const PIECE = 13u;
const PAIRS = PIECE * P + 2u;
const STRIDE = PAIRS + P * P;
// before the replicas: the vertices, then the facets with their offsets
const REPLICAS = 4u * (NV + F);
const WORDS = (P + 31u) / 32u;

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

// the vertices four at a time: their x, their y, their z
const FOURS = (NV + 3u) / 4u;
var<workgroup> fours: array<vec4f, 3u * FOURS>;
var<workgroup> facet: array<vec4f, max(F, 1u)>;
var<workgroup> place: array<vec4f, 2u * G * P>;
var<workgroup> turned: array<vec4f, 2u * G * P>;
var<workgroup> forces: array<atomic<u32>, 3u * G>;

fn pcg4d(seed: vec4u) -> vec4u {
    var v = seed * 1664525u + 1013904223u;
    v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
    v ^= v >> vec4u(16u);
    v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
    return v;
}

fn normals(a: u32, b: u32, step: u32) -> vec4f {
    let h = vec4f(pcg4d(vec4u(a, b, step, run.seed)));
    let u = (h.xy + 1.0) * 2.3283064e-10;
    let t = 2.0 * PI * 2.3283064e-10 * h.zw;
    let q = sqrt(-2.0 * log(min(u, vec2f(1.0))));
    return vec4f(q.x * cos(t.x), q.x * sin(t.x), q.y * cos(t.y), q.y * sin(t.y));
}

// v turned by the unit quaternion q (x, y, z, w), and by its inverse
fn turn(q: vec4f, v: vec3f) -> vec3f {
    let t = 2.0 * cross(q.xyz, v);
    return v + q.w * t + cross(q.xyz, t);
}
fn back(q: vec4f, v: vec3f) -> vec3f {
    let t = 2.0 * cross(v, q.xyz);
    return v + q.w * t + cross(t, q.xyz);
}

// the vertex furthest along u of the solid turned by q, about its centre
fn furthest(q: vec4f, u: vec3f) -> vec3f {
    let d = back(q, u);
    var most = -1e9;
    var best = 0u;
    var heights = vec4f(0.0);
    for (var k = 0u; k < 3u * FOURS; k += 3u) {
        let h = fours[k] * d.x + fours[k + 1u] * d.y + fours[k + 2u] * d.z;
        let m = max(max(h.x, h.y), max(h.z, h.w));
        if m > most { most = m; best = k; heights = h; }
    }
    let c = select(select(select(3u, 2u, heights.z == most), 1u, heights.y == most), 0u, heights.x == most);
    return turn(q, vec3f(fours[best][c], fours[best + 1u][c], fours[best + 2u][c]));
}

// octahedral packing of a unit vector into an integer that a float holds exactly; 0 is none
fn pack(u: vec3f) -> f32 {
    let a = u / (abs(u.x) + abs(u.y) + abs(u.z));
    let s = select(vec2f(-1.0), vec2f(1.0), a.xy >= vec2f(0.0));
    let o = select(a.xy, (1.0 - abs(a.yx)) * s, a.z < 0.0);
    let g = round((o * 0.5 + 0.5) * 2047.0);
    return g.x * 2048.0 + g.y + 1.0;
}
fn unpack(f: f32) -> vec3f {
    let n = u32(f) - 1u;
    let o = vec2f(f32(n / 2048u), f32(n % 2048u)) / 2047.0 * 2.0 - 1.0;
    var v = vec3f(o, 1.0 - abs(o.x) - abs(o.y));
    let t = max(-v.z, 0.0);
    v.x += select(t, -t, v.x >= 0.0);
    v.y += select(t, -t, v.y >= 0.0);
    return normalize(v);
}

struct Near {
    // from a's core to b's
    u: vec3f,
    // distance of the cores along u; negative when they overlap
    gap: f32,
    // the point of a's core, from a's centre
    at: vec3f,
}

// weights of the point of the triangle nearest the origin (Ericson, Real-Time Collision Detection 5.1.5)
fn triangle(a: vec3f, b: vec3f, c: vec3f) -> vec3f {
    let ab = b - a; let ac = c - a;
    let d1 = -dot(ab, a); let d2 = -dot(ac, a);
    if d1 <= 0.0 && d2 <= 0.0 { return vec3f(1.0, 0.0, 0.0); }
    let d3 = -dot(ab, b); let d4 = -dot(ac, b);
    if d3 >= 0.0 && d4 <= d3 { return vec3f(0.0, 1.0, 0.0); }
    let vc = d1 * d4 - d3 * d2;
    if vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0 { let t = d1 / (d1 - d3); return vec3f(1.0 - t, t, 0.0); }
    let d5 = -dot(ab, c); let d6 = -dot(ac, c);
    if d6 >= 0.0 && d5 <= d6 { return vec3f(0.0, 0.0, 1.0); }
    let vb = d5 * d2 - d1 * d6;
    if vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0 { let t = d2 / (d2 - d6); return vec3f(1.0 - t, 0.0, t); }
    let va = d3 * d6 - d5 * d4;
    if va <= 0.0 && d4 - d3 >= 0.0 && d5 - d6 >= 0.0 {
        let t = (d4 - d3) / ((d4 - d3) + (d5 - d6));
        return vec3f(0.0, 1.0 - t, t);
    }
    let s = 1.0 / (va + vb + vc);
    return vec3f(va * s, vb * s, vc * s);
}

// the nearest points of the cores of a and b (scale k), b's centre at d from a's; `limit`: a gap that needs
// no further look
fn near(qa: vec4f, qb: vec4f, d: vec3f, k: f32, first: vec3f, limit: f32) -> Near {
    var w: array<vec3f, 4>;
    var x: array<vec3f, 4>;
    var n = 0u;
    var u = first;
    var best = Near(first, -1e9, vec3f(0.0));
    // the point of a that is nearest, by the points kept
    var foot = vec3f(0.0);
    var length2 = 1e18;
    for (var round = 0u; round < 5u; round++) {
        let a = k * furthest(qa, u);
        let b = d + k * furthest(qb, -u);
        let s = b - a;
        let gap = dot(s, u);
        if gap > best.gap { best = Near(u, gap, a); }
        if gap >= limit { return best; }
        // no vertex pair is nearer along u than the nearest point known: it is the distance
        if n > 0u && sqrt(length2) - gap < 2e-4 { break; }
        w[n] = s;
        x[n] = a;
        n++;
        var l = vec4f(1.0, 0.0, 0.0, 0.0);
        if n == 2u {
            let e = w[1] - w[0];
            let t = clamp(-dot(w[0], e) / max(dot(e, e), 1e-12), 0.0, 1.0);
            l = vec4f(1.0 - t, t, 0.0, 0.0);
        } else if n == 3u {
            l = vec4f(triangle(w[0], w[1], w[2]), 0.0);
        } else if n == 4u {
            // the origin is inside, or nearest to one of the three new faces
            var least = 1e18;
            var inside = true;
            for (var f = 0u; f < 3u; f++) {
                let i = f; let j = (f + 1u) % 3u; let o = (f + 2u) % 3u;
                let m = cross(w[j] - w[i], w[3] - w[i]);
                if dot(m, w[i]) * dot(m, w[o] - w[i]) < 0.0 { continue; }
                inside = false;
                let t = triangle(w[i], w[j], w[3]);
                let p = t.x * w[i] + t.y * w[j] + t.z * w[3];
                if dot(p, p) < least {
                    least = dot(p, p);
                    l = vec4f(0.0, 0.0, 0.0, t.z);
                    l[i] = t.x; l[j] = t.y;
                }
            }
            if inside { return best; }
        }
        // keep the points that carry the nearest point
        var p = vec3f(0.0);
        var at = vec3f(0.0);
        var m = 0u;
        for (var i = 0u; i < n; i++) {
            if l[i] <= 0.0 { continue; }
            p += l[i] * w[i];
            at += l[i] * x[i];
            w[m] = w[i]; x[m] = x[i];
            m++;
        }
        n = m;
        let next = dot(p, p);
        if next < 1e-10 { return best; }
        // the nearest point of a face or an edge is the contact, wherever u's own vertex is
        best.at = at;
        foot = at;
        if next >= length2 * 0.999999 { break; }
        length2 = next;
        u = p / sqrt(next);
        if n == 4u { break; }
    }
    if length2 < 1e17 { return Near(u, sqrt(length2), foot); }
    return best;
}

@compute @workgroup_size(G * P)
fn main(@builtin(local_invocation_index) local: u32, @builtin(workgroup_id) group: vec3u) {
    let g = local / P;
    let i = local % P;
    let replica = group.x * G + g;
    let base = REPLICAS + replica * STRIDE;
    let mine = base + PIECE * i;
    let tail = base + PIECE * P;
    let hints = base + PAIRS + P * i;
    for (var k = local; k < 3u * FOURS; k += G * P) {
        // the last four are filled up with the last vertex
        for (var c = 0u; c < 4u; c++) { fours[k][c] = state[4u * min(4u * (k / 3u) + c, NV - 1u) + k % 3u]; }
    }
    for (var k = local; k < F; k += G * P) {
        let f = 4u * (NV + k);
        facet[k] = vec4f(state[f], state[f + 1u], state[f + 2u], state[f + 3u]);
    }
    var c = vec3f(state[mine], state[mine + 1u], state[mine + 2u]);
    var q = vec4f(state[mine + 3u], state[mine + 4u], state[mine + 5u], state[mine + 6u]);
    var v = vec3f(state[mine + 7u], state[mine + 8u], state[mine + 9u]);
    var w = vec3f(state[mine + 10u], state[mine + 11u], state[mine + 12u]);
    var size = state[tail];
    var size_speed = state[tail + 1u];
    var half = 0u;
    var slot = 0u;
    place[local] = vec4f(c, 0.0);
    turned[local] = q;
    for (var k = i; k < 3u; k += P) { atomicStore(&forces[k * G + g], 0u); }
    workgroupBarrier();

    for (var step = run.first; step < run.first + run.count; step++) {
        var pressure = run.pressure;
        var sigma = 0.0;
        var soft = 0.5;
        if step < run.compress {
            pressure *= 3.0;
            sigma = 0.015 * run.noise * (1.0 - f32(step) / f32(run.compress));
        } else if step < run.compress + run.morph {
            let left = 1.0 - f32(step - run.compress) / f32(run.morph);
            sigma = 0.004 * run.noise * left;
            soft = select(LEAST, max(0.5 * left, LEAST), run.compress > 0u);
        } else {
            pressure *= pow(10.0, -4.0 * f32(step - run.compress - run.morph) / f32(run.settle));
            soft = LEAST;
        }
        let k = 1.0 - 2.0 * soft;
        let ball = soft >= 0.4999;
        let old = half * G * P + g * P;
        let reach = 2.0 * (k * CIRC + soft);

        // the pieces within reach, a bit each: long solids may have most of the others there
        var others = array<u32, WORDS>();
        for (var j = 0u; j < P; j++) {
            let d = place[old + j].xyz - c;
            if j != i && dot(d, d) < reach * reach { others[j / 32u] |= 1u << (j % 32u); }
        }
        var pull = vec3f(0.0);
        var twist = vec3f(0.0);
        var word = 0u;
        loop {
            while word < WORDS && others[word] == 0u { word++; }
            if word == WORDS { break; }
            let j = 32u * word + firstTrailingBit(others[word]);
            others[word] &= others[word] - 1u;
            let d = place[old + j].xyz - c;
            if ball {
                let l = max(length(d), 1e-6);
                pull += 2.0 * (1.0 - l) / l * d;
                continue;
            }
            // both pieces look at the pair from the one of the lower number, and see the same
            let lower = i < j;
            let e = select(-d, d, lower);
            let known = state[hints + j];
            var u = normalize(e + vec3f(1e-9, 0.0, 0.0));
            if known > 0.0 { u = unpack(known); }
            let qj = turned[old + j];
            var hit: Near;
            if lower { hit = near(q, qj, e, k, u, 2.0 * soft); } else { hit = near(qj, q, e, k, u, 2.0 * soft); }
            state[hints + j] = pack(hit.u);
            let depth = 2.0 * soft - hit.gap;
            if depth <= 0.0 { continue; }
            // the contact in the middle of the overlap, from this piece's centre
            let at = select(hit.at + hit.u * hit.gap - e, hit.at, lower);
            let push = 2.0 * depth * select(-hit.u, hit.u, lower);
            pull += push;
            twist += cross(at, push);
        }

        var force = 0.0;
        let r = length(c);
        if r + k * CIRC + soft > size * INNER {
            if F == 0u {
                for (var n = 0u; n < NV; n++) {
                    let four = 3u * (n / 4u);
                    let at = k * turn(q, vec3f(fours[four][n % 4u], fours[four + 1u][n % 4u], fours[four + 2u][n % 4u]));
                    let p = c + at;
                    let l = length(p);
                    let depth = l + soft - size;
                    if depth <= 0.0 { continue; }
                    let push = 2.0 * depth * p / l;
                    pull += push;
                    twist += cross(at, push);
                    force += 2.0 * depth;
                }
            } else {
                for (var n = 0u; n < F; n++) {
                    let wall = facet[n];
                    let height = dot(wall.xyz, c) + soft - size * wall.w;
                    if height + k * CIRC <= 0.0 { continue; }
                    let at = k * furthest(q, wall.xyz);
                    let depth = height + dot(wall.xyz, at);
                    if depth <= 0.0 { continue; }
                    pull += 2.0 * depth * wall.xyz;
                    twist += 2.0 * depth * cross(at, wall.xyz);
                    force += 2.0 * depth * wall.w;
                }
            }
        }
        if force > 0.0 { atomicAdd(&forces[slot * G + g], u32(min(force * FORCE_ONE, 4.0e7))); }

        v = MOMENTUM * v - POSE_RATE * pull;
        w = select(MOMENTUM * w - TURN_RATE * twist, vec3f(0.0), ball);
        v *= min(1.0, CAP / max(length(v), 1e-12));
        w *= min(1.0, CAP / max(length(w), 1e-12));
        c += v;
        var t = w;
        if sigma > 0.0 {
            let a = normals(replica, 2u * i, step);
            let b = normals(replica, 2u * i + 1u, step);
            c += sigma * a.xyz;
            if !ball { t += 1.5 * sigma * vec3f(a.w, b.xy); }
        }
        // the turn t after q
        let s = vec4f(0.5 * t, 1.0);
        q = normalize(vec4f(s.w * q.xyz + q.w * s.xyz + cross(s.xyz, q.xyz), s.w * q.w - dot(s.xyz, q.xyz)));
        half = 1u - half;
        place[half * G * P + local] = vec4f(c, 0.0);
        turned[half * G * P + local] = q;
        workgroupBarrier();

        let total = f32(atomicLoad(&forces[slot * G + g])) / FORCE_ONE;
        size_speed = clamp(MOMENTUM * size_speed - SIZE_RATE * (pressure - total), -CAP, CAP);
        if step < run.hold { size_speed = 0.0; }
        size += size_speed;
        if i == 0u { atomicStore(&forces[((slot + 2u) % 3u) * G + g], 0u); }
        slot = (slot + 1u) % 3u;
    }

    state[mine] = c.x; state[mine + 1u] = c.y; state[mine + 2u] = c.z;
    state[mine + 3u] = q.x; state[mine + 4u] = q.y; state[mine + 5u] = q.z; state[mine + 6u] = q.w;
    state[mine + 7u] = v.x; state[mine + 8u] = v.y; state[mine + 9u] = v.z;
    state[mine + 10u] = w.x; state[mine + 11u] = w.y; state[mine + 12u] = w.z;
    if i == 0u { state[tail] = size; state[tail + 1u] = size_speed; }
}
