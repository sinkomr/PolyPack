// Equal polytopes in a polytope or a ball of the same dimension D (4 to 10): the dynamics of
// solids.wgsl with a rotation matrix for each piece. The distance of two cores is the least norm
// in the difference of their vertices, found on a few of them at a time (a pairwise Frank-Wolfe
// descent), which is the same in every dimension.
//
// Written by polytopes.rs: D, P, G, F, CIRC, UNIT, INNER, SIZE_RATE, LEAST as in solids.wgsl; NV
// vertices, or none and SHAPE 1: a cube, 2: a cross-polytope, 3: a demicube (even number of minus
// signs), whose coordinates have the size CORNER.

const POSE_RATE = 0.04;
const MOMENTUM = 0.85;
const CAP = 0.03;
const FORCE_ONE = 4194304.0;
const ACTIVE = 6u;
const ROUNDS = 6u;
const PIECE = 2u * D + 2u * D * D;
const PAIRS = PIECE * P + 2u;
const STRIDE = PAIRS + P * P * D;
const REPLICAS = NV * D + F * (D + 1u);
// a piece in workgroup memory: its centre, then its matrix row by row
const PLACE = D + D * D;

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
    // the softness at the end
    least: f32,
}

var<immediate> run: Run;
@group(0) @binding(0) var<storage, read_write> state: array<f32>;
var<workgroup> places: array<f32, 2u * G * P * PLACE>;
var<workgroup> vertex: array<f32, max(NV * D, 1u)>;
var<workgroup> forces: array<atomic<u32>, 3u * G>;

alias Vec = array<f32, D>;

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
    let t = 6.2831853 * 2.3283064e-10 * h.zw;
    let q = sqrt(-2.0 * log(min(u, vec2f(1.0))));
    return vec4f(q.x * cos(t.x), q.x * sin(t.x), q.y * cos(t.y), q.y * sin(t.y));
}

// the vertex furthest along `sign` u of the piece at `at` in `places`, from its centre, times k
fn furthest(at: u32, u: ptr<function, Vec>, sign: f32, k: f32, out: ptr<function, Vec>) {
    var d: Vec;
    for (var c = 0u; c < D; c++) {
        var s = 0.0;
        for (var r = 0u; r < D; r++) { s += places[at + D + r * D + c] * (*u)[r]; }
        d[c] = s * sign;
    }
    var v: Vec;
    if SHAPE == 0u {
        var most = -1e9;
        var best = 0u;
        for (var n = 0u; n < NV; n++) {
            var h = 0.0;
            for (var c = 0u; c < D; c++) { h += vertex[n * D + c] * d[c]; }
            if h > most { most = h; best = n; }
        }
        for (var c = 0u; c < D; c++) { v[c] = vertex[best * D + c]; }
    } else if SHAPE == 2u {
        var best = 0u;
        for (var c = 1u; c < D; c++) { if abs(d[c]) > abs(d[best]) { best = c; } }
        v[best] = select(-CORNER, CORNER, d[best] >= 0.0);
    } else {
        var minus = 0u;
        var least = 0u;
        for (var c = 0u; c < D; c++) {
            v[c] = select(-CORNER, CORNER, d[c] >= 0.0);
            if d[c] < 0.0 { minus++; }
            if abs(d[c]) < abs(d[least]) { least = c; }
        }
        if SHAPE == 3u && minus % 2u == 1u { v[least] = -v[least]; }
    }
    for (var r = 0u; r < D; r++) {
        var s = 0.0;
        for (var c = 0u; c < D; c++) { s += places[at + D + r * D + c] * v[c]; }
        (*out)[r] = k * s;
    }
}

struct Near { u: Vec, gap: f32, at: Vec }

// the nearest points of the cores of the pieces at a and b, b's centre at d from a's; see solids.wgsl
fn near(a: u32, b: u32, d: ptr<function, Vec>, k: f32, first: ptr<function, Vec>, limit: f32) -> Near {
    let soft_gap = limit;
    var w: array<Vec, ACTIVE>;
    var x: array<Vec, ACTIVE>;
    var load: array<f32, ACTIVE>;
    var n = 0u;
    var v: Vec;
    var u = *first;
    var best: Near;
    best.u = u;
    best.gap = -1e9;
    var length = 1e9;
    for (var round = 0u; round < ROUNDS; round++) {
        var p: Vec;
        var q: Vec;
        furthest(a, &u, 1.0, k, &p);
        furthest(b, &u, -1.0, k, &q);
        var gap = 0.0;
        for (var c = 0u; c < D; c++) { q[c] += (*d)[c] - p[c]; gap += q[c] * u[c]; }
        if gap > best.gap { best.gap = gap; best.u = u; best.at = p; }
        if gap >= limit { return best; }
        if n > 0u && length - gap < 0.02 * soft_gap { break; }
        var slot = n;
        if n < ACTIVE { n++; } else {
            // the point that carries least gives way
            slot = 0u;
            for (var i = 1u; i < n; i++) { if load[i] < load[slot] { slot = i; } }
        }
        let gone = load[slot];
        if n == 1u { v = q; load[0] = 1.0; } else {
            for (var c = 0u; c < D; c++) { v[c] += gone * (q[c] - w[slot][c]); }
            load[slot] = gone;
        }
        w[slot] = q;
        x[slot] = p;
        for (var t = 0u; t < 2u * n && n > 1u; t++) {
            var low = 0u; var high = 0u;
            var least = 1e18; var most = -1e18;
            for (var i = 0u; i < n; i++) {
                var h = 0.0;
                for (var c = 0u; c < D; c++) { h += w[i][c] * v[c]; }
                if h < least { least = h; low = i; }
                if h > most && load[i] > 0.0 { most = h; high = i; }
            }
            if most - least < 1e-6 { break; }
            var e2 = 0.0;
            for (var c = 0u; c < D; c++) { let e = w[high][c] - w[low][c]; e2 += e * e; }
            let by = min((most - least) / max(e2, 1e-9), load[high]);
            load[high] -= by;
            load[low] += by;
            for (var c = 0u; c < D; c++) { v[c] += by * (w[low][c] - w[high][c]); }
        }
        var l2 = 0.0;
        for (var c = 0u; c < D; c++) { l2 += v[c] * v[c]; }
        length = sqrt(l2);
        if length < 1e-6 { return best; }
        for (var c = 0u; c < D; c++) { u[c] = v[c] / length; }
    }
    if n > 0u && length < 1e8 {
        best.u = u;
        best.gap = length;
        for (var c = 0u; c < D; c++) {
            var s = 0.0;
            for (var i = 0u; i < n; i++) { s += load[i] * x[i][c]; }
            best.at[c] = s;
        }
    }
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
    let hints = base + PAIRS + P * i * D;
    for (var k = local; k < NV * D; k += G * P) { vertex[k] = state[k]; }
    var c: Vec;
    var v: Vec;
    var turn: array<f32, D * D>;
    var spin: array<f32, D * D>;
    for (var k = 0u; k < D; k++) { c[k] = state[mine + k]; v[k] = state[mine + D + k]; places[local * PLACE + k] = c[k]; }
    for (var k = 0u; k < D * D; k++) {
        turn[k] = state[mine + 2u * D + k];
        spin[k] = state[mine + 2u * D + D * D + k];
        places[local * PLACE + D + k] = turn[k];
    }
    var size = state[tail];
    var size_speed = state[tail + 1u];
    var half = 0u;
    var slot = 0u;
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
            if run.compress > 0u { soft = max(0.5 * left, run.least); } else {
                // from a packing: down from LEAST, and the pressure with it, or cores would meet
                soft = LEAST * pow(run.least / LEAST, 1.0 - left);
                pressure *= soft / LEAST;
            }
        } else {
            pressure *= pow(10.0, -4.0 * f32(step - run.compress - run.morph) / f32(run.settle));
            soft = run.least;
            pressure *= select(1.0, run.least / LEAST, run.compress == 0u);
        }
        let k = 1.0 - 2.0 * soft;
        let ball = soft >= 0.4999;
        let old = half * G * P * PLACE + g * P * PLACE;
        let self_at = old + i * PLACE;
        let reach = 2.0 * (k * CIRC + soft);
        var pull: Vec;
        var twist: array<f32, D * D>;

        var others: array<u32, P>;
        var count = 0u;
        for (var j = 0u; j < P; j++) {
            var d2 = 0.0;
            for (var n = 0u; n < D; n++) { let e = places[old + j * PLACE + n] - c[n]; d2 += e * e; }
            if j != i && d2 < reach * reach { others[count] = j; count++; }
        }
        for (var m = 0u; m < count; m++) {
            let j = others[m];
            var d: Vec;
            var l2 = 0.0;
            // both look at the pair from the piece of the lower number, and see the same
            let side = select(-1.0, 1.0, i < j);
            for (var n = 0u; n < D; n++) { d[n] = side * (places[old + j * PLACE + n] - c[n]); l2 += d[n] * d[n]; }
            let l = max(sqrt(l2), 1e-6);
            if ball {
                for (var n = 0u; n < D; n++) { pull[n] += 2.0 * (1.0 - l) / l * side * d[n]; }
                continue;
            }
            var u: Vec;
            var known = 0.0;
            for (var n = 0u; n < D; n++) { u[n] = state[hints + j * D + n]; known += abs(u[n]); }
            if known == 0.0 { for (var n = 0u; n < D; n++) { u[n] = d[n] / l; } }
            let there = old + j * PLACE;
            var hit = near(select(there, self_at, i < j), select(self_at, there, i < j), &d, k, &u, 2.0 * soft);
            for (var n = 0u; n < D; n++) { state[hints + j * D + n] = hit.u[n]; }
            let depth = 2.0 * soft - hit.gap;
            if depth <= 0.0 { continue; }
            var at: Vec;
            for (var n = 0u; n < D; n++) { at[n] = select(hit.at[n] + hit.u[n] * hit.gap - d[n], hit.at[n], i < j); }
            for (var n = 0u; n < D; n++) {
                let push = 2.0 * depth * side * hit.u[n];
                pull[n] += push;
                for (var o = 0u; o < D; o++) { twist[n * D + o] += push * at[o]; }
            }
        }

        var force = 0.0;
        var r2 = 0.0;
        for (var n = 0u; n < D; n++) { r2 += c[n] * c[n]; }
        let r = sqrt(r2);
        if r + k * CIRC + soft > size * INNER {
            if F == 0u {
                // all vertices are as far from the centre: the furthest out lies along it
                var u: Vec;
                for (var n = 0u; n < D; n++) { u[n] = c[n] / max(r, 1e-6); }
                for (var again = 0u; again < 3u; again++) {
                    var at: Vec;
                    furthest(self_at, &u, 1.0, k, &at);
                    var l2 = 0.0;
                    for (var n = 0u; n < D; n++) { let q = c[n] + at[n]; l2 += q * q; }
                    let l = sqrt(l2);
                    let depth = l + soft - size;
                    if depth <= 0.0 { break; }
                    for (var n = 0u; n < D; n++) {
                        let push = 2.0 * depth * (c[n] + at[n]) / l;
                        pull[n] += push;
                        for (var o = 0u; o < D; o++) { twist[n * D + o] += push * at[o]; }
                        // another vertex: away from the one just seen
                        u[n] = u[n] - 0.7 * at[n] / max(k * CIRC, 1e-3);
                    }
                    force += 2.0 * depth;
                }
            } else {
                for (var f = 0u; f < F; f++) {
                    let wall = NV * D + f * (D + 1u);
                    let far = state[wall + D] / UNIT;
                    var height = soft - size * far;
                    var u: Vec;
                    for (var n = 0u; n < D; n++) { u[n] = state[wall + n]; height += u[n] * c[n]; }
                    if height + k * CIRC <= 0.0 { continue; }
                    var at: Vec;
                    furthest(self_at, &u, 1.0, k, &at);
                    var depth = height;
                    for (var n = 0u; n < D; n++) { depth += u[n] * at[n]; }
                    if depth <= 0.0 { continue; }
                    for (var n = 0u; n < D; n++) {
                        pull[n] += 2.0 * depth * u[n];
                        for (var o = 0u; o < D; o++) { twist[n * D + o] += 2.0 * depth * u[n] * at[o]; }
                    }
                    force += 2.0 * depth * far;
                }
            }
        }
        if force > 0.0 { atomicAdd(&forces[slot * G + g], u32(min(force * FORCE_ONE, 4.0e7))); }

        var v2 = 0.0;
        for (var n = 0u; n < D; n++) { v[n] = MOMENTUM * v[n] - POSE_RATE * pull[n]; v2 += v[n] * v[n]; }
        let slow = min(1.0, CAP / sqrt(max(v2, 1e-20)));
        half = 1u - half;
        let next = (half * G * P + local) * PLACE;
        for (var n = 0u; n < D; n++) {
            v[n] *= slow;
            c[n] += v[n];
            if sigma > 0.0 { c[n] += sigma * normals(replica, i * 32u + n / 4u, step)[n % 4u]; }
            places[next + n] = c[n];
        }
        if !ball {
            var s2 = 0.0;
            for (var n = 0u; n < D; n++) {
                for (var o = 0u; o < D; o++) {
                    let t = n * D + o;
                    spin[t] = MOMENTUM * spin[t] - POSE_RATE * (twist[t] - twist[o * D + n]);
                    s2 += 0.5 * spin[t] * spin[t];
                }
            }
            let calm = min(1.0, CAP / sqrt(max(s2, 1e-20)));
            var by: array<f32, D * D>;
            var noise = 0u;
            for (var n = 0u; n < D; n++) {
                for (var o = n + 1u; o < D; o++) {
                    spin[n * D + o] *= calm;
                    spin[o * D + n] = -spin[n * D + o];
                    var t = spin[n * D + o];
                    if sigma > 0.0 { t += 1.5 * sigma * normals(replica, i * 32u + 8u + noise / 4u, step)[noise % 4u]; }
                    noise++;
                    by[n * D + o] = t;
                    by[o * D + n] = -t;
                }
            }
            // turn += by turn, then back to a rotation: a Newton step for the polar factor
            var made: array<f32, D * D>;
            for (var n = 0u; n < D; n++) {
                for (var o = 0u; o < D; o++) {
                    var s = turn[n * D + o];
                    for (var t = 0u; t < D; t++) { s += by[n * D + t] * turn[t * D + o]; }
                    made[n * D + o] = s;
                }
            }
            for (var n = 0u; n < D; n++) {
                for (var o = 0u; o < D; o++) {
                    var s = 0.0;
                    for (var t = 0u; t < D; t++) { s += made[t * D + n] * made[t * D + o]; }
                    by[n * D + o] = select(0.0, 1.5, n == o) - 0.5 * s;
                }
            }
            for (var n = 0u; n < D; n++) {
                for (var o = 0u; o < D; o++) {
                    var s = 0.0;
                    for (var t = 0u; t < D; t++) { s += made[n * D + t] * by[t * D + o]; }
                    turn[n * D + o] = s;
                }
            }
        }
        for (var n = 0u; n < D * D; n++) { places[next + D + n] = turn[n]; }
        workgroupBarrier();

        let total = f32(atomicLoad(&forces[slot * G + g])) / FORCE_ONE;
        size_speed = clamp(MOMENTUM * size_speed - SIZE_RATE * (pressure - total), -CAP, CAP);
        if step < run.hold { size_speed = 0.0; }
        size += size_speed;
        if i == 0u { atomicStore(&forces[((slot + 2u) % 3u) * G + g], 0u); }
        slot = (slot + 1u) % 3u;
    }

    for (var k = 0u; k < D; k++) { state[mine + k] = c[k]; state[mine + D + k] = v[k]; }
    for (var k = 0u; k < D * D; k++) { state[mine + 2u * D + k] = turn[k]; state[mine + 2u * D + D * D + k] = spin[k]; }
    if i == 0u { state[tail] = size; state[tail + 1u] = size_speed; }
}
