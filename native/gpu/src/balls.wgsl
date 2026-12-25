// Balls of diameter 1 in a ball or a convex polytope, in any dimension: many independent runs of
// the dynamics of harden.wgsl (the same energy, momentum, schedule and constants), for pieces that
// have no angle and no softer shape. No neighbour lists: P is at most a few hundred, and in many
// dimensions nearly every ball is every other's neighbour.
//
// The constants in capitals come before this text, written by balls.rs for one problem:
//   D, P, G      dimension, balls, replicas per workgroup
//   F            the polytope's facets; 0: the container is a ball
//   UNIT         the size variable per unit of the container's size
//   INNER        the container's inradius per unit of the size variable
//   SIZE_RATE

const POSE_RATE = 0.04;
const MOMENTUM = 0.85;
const CAP = 0.05;
const FORCE_ONE = 16777216.0;
// floats of a replica: position and velocity of each ball, the inradius and its velocity
const STRIDE = 2u * D * P + 2u;
// the facets come first in `state`: normal and offset
const REPLICAS = F * (D + 1u);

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

var<workgroup> at: array<f32, 2u * G * P * D>;
var<workgroup> forces: array<atomic<u32>, 3u * G>;

fn pcg4d(seed: vec4u) -> vec4u {
    var v = seed * 1664525u + 1013904223u;
    v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
    v ^= v >> vec4u(16u);
    v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
    return v;
}

@compute @workgroup_size(G * P)
fn main(@builtin(local_invocation_index) local: u32, @builtin(workgroup_id) group: vec3u) {
    let g = local / P;
    let i = local % P;
    let mates = g * P * D;
    let mine = local * D;
    let replica = group.x * G + g;
    let base = REPLICAS + replica * STRIDE;
    let tail = base + 2u * D * P;
    var x: array<f32, D>;
    var speed: array<f32, D>;
    for (var k = 0u; k < D; k++) {
        x[k] = state[base + 2u * D * i + k];
        speed[k] = state[base + 2u * D * i + D + k];
        at[mine + k] = x[k];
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
        if step < run.compress {
            pressure *= 3.0;
            sigma = 0.015 * run.noise * (1.0 - f32(step) / f32(run.compress));
        } else if step < run.compress + run.morph {
            sigma = 0.004 * run.noise * (1.0 - f32(step - run.compress) / f32(run.morph));
        } else {
            pressure *= pow(10.0, -4.0 * f32(step - run.compress - run.morph) / f32(run.settle));
        }

        var gradient: array<f32, D>;
        let old = half * G * P * D + mates;
        for (var j = 0u; j < P; j++) {
            if j == i { continue; }
            var d: array<f32, D>;
            var d2 = 0.0;
            for (var k = 0u; k < D; k++) {
                d[k] = at[old + j * D + k] - x[k];
                d2 += d[k] * d[k];
            }
            if d2 >= 1.0 { continue; }
            let f = 2.0 * (inverseSqrt(max(d2, 1e-12)) - 1.0);
            for (var k = 0u; k < D; k++) { gradient[k] += f * d[k]; }
        }
        var push = 0.0;
        var r2 = 0.0;
        for (var k = 0u; k < D; k++) { r2 += x[k] * x[k]; }
        let r = sqrt(r2);
        if r + 0.5 > size * INNER {
            if F == 0u {
                push = 2.0 * (r + 0.5 - size);
                for (var k = 0u; k < D; k++) { gradient[k] += push * x[k] / r; }
            } else {
                for (var f = 0u; f < F; f++) {
                    let plane = f * (D + 1u);
                    var height = 0.5;
                    for (var k = 0u; k < D; k++) { height += state[plane + k] * x[k]; }
                    let reach = state[plane + D] / UNIT;
                    let depth = height - size * reach;
                    if depth <= 0.0 { continue; }
                    for (var k = 0u; k < D; k++) { gradient[k] += 2.0 * depth * state[plane + k]; }
                    push += 2.0 * depth * reach;
                }
            }
        }
        if push > 0.0 { atomicAdd(&forces[slot * G + g], u32(min(push * FORCE_ONE, 1.0e8))); }

        var v2 = 0.0;
        for (var k = 0u; k < D; k++) {
            speed[k] = MOMENTUM * speed[k] - POSE_RATE * gradient[k];
            v2 += speed[k] * speed[k];
        }
        let slow = min(1.0, CAP / sqrt(max(v2, 1e-20)));
        half = 1u - half;
        for (var k = 0u; k < D; k += 4u) {
            var n = vec4f(0.0);
            if sigma > 0.0 {
                let h = vec4f(pcg4d(vec4u(replica * 4u + k / 4u, i, step, run.seed)));
                let u = (h.xy + 1.0) * 2.3283064e-10;
                let a = 2.0 * 3.14159265 * 2.3283064e-10 * h.zw;
                let q = sigma * sqrt(-2.0 * log(min(u, vec2f(1.0))));
                n = vec4f(q.x * cos(a.x), q.x * sin(a.x), q.y * cos(a.y), q.y * sin(a.y));
            }
            for (var c = 0u; c < 4u && k + c < D; c++) {
                speed[k + c] *= slow;
                x[k + c] += speed[k + c] + n[c];
                at[half * G * P * D + mine + k + c] = x[k + c];
            }
        }
        workgroupBarrier();

        let force = f32(atomicLoad(&forces[slot * G + g])) / FORCE_ONE;
        size_speed = clamp(MOMENTUM * size_speed - SIZE_RATE * (pressure - force), -CAP, CAP);
        if step < run.hold { size_speed = 0.0; }
        size += size_speed;
        if i == 0u { atomicStore(&forces[((slot + 2u) % 3u) * G + g], 0u); }
        slot = (slot + 1u) % 3u;
    }

    for (var k = 0u; k < D; k++) {
        state[base + 2u * D * i + k] = x[k];
        state[base + 2u * D * i + D + k] = speed[k];
    }
    if i == 0u {
        state[tail] = size;
        state[tail + 1u] = size_speed;
    }
}
