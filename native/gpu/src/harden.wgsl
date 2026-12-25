// Soft-to-rigid hardening (after Yohei Nakajima; docs/methods/harden.md) of many independent
// replicas, in single precision: the dynamics of native/flat/src/methods/harden.rs.
//
// One invocation moves one piece. A workgroup holds G replicas of P pieces, so nothing is shared
// between workgroups. The poses of a step are read from one half of `poses` and written to the
// other, which leaves one barrier per step.
//
// The constants in capitals come before this text, written by shader.rs for one problem:
//   N, M, P, G   piece sides, container sides (0: circle), pieces, replicas per workgroup
//   K            most neighbours a piece keeps
//   R1, I1       circumradius and inradius of the piece of side 1 (N = 0: 0 and the disk's radius)
//   APOTHEM      container inradius at size 1
//   UNIT         container size variable per unit of size
//   CAP          largest translation in a step
//   LENGTH       the piece's inscribed diameter
//   SKIN, SKIN_NOISE, SKIN_MOST
//                how far beyond contact the neighbour lists reach: the first without noise, plus
//                the second per unit of a step's noise, up to the third
//   RIGID        true: the true shape throughout; false: from the inscribed disk to the polygon

const PI = 3.14159265358979;
const STEP = 2.0 * PI / f32(max(N, 1u));
const NORMAL0 = PI / 2.0 + 0.5 * STEP;
const WALL_STEP = 2.0 * PI / f32(max(M, 1u));
const MOMENTUM = 0.85;
const POSE_RATE = 0.04;
const SIZE_RATE = 0.02;
const TURN_CAP = 0.03;
// above this softness a piece is a pure disk and receives no torque
const DISK_TAU = 0.9999;
// the wall forces of a replica are summed in fixed point: workgroup memory has no float atomics
const FORCE_ONE = 16777216.0 / LENGTH;
// floats of a replica in `state`: x, y, theta and their velocities per piece, then the
// container's size variable and its velocity
const STRIDE = 6u * P + 2u;

struct Run {
    // steps [first, first + count) of the schedule
    first: u32,
    count: u32,
    compress: u32,
    morph: u32,
    settle: u32,
    seed: u32,
    pressure: f32,
    noise: f32,
    // steps at the start through which the container keeps its size
    hold: u32,
}

var<immediate> run: Run;
@group(0) @binding(0) var<storage, read_write> state: array<f32>;

var<workgroup> poses: array<vec4f, 2u * G * P>;
var<workgroup> lists: array<u32, G * P * (K / 2u)>;
// three slots each, used in turn: one is written, one read and one cleared in a step
var<workgroup> forces: array<atomic<u32>, 3u * G>;
var<workgroup> stale: array<atomic<u32>, 3u * G>;

// a core scaled by `scale`, dilated by a disk of radius `pad`
struct Soft { scale: f32, pad: f32, tau: f32 }

fn soft_at(step: u32) -> Soft {
    if N == 0u { return Soft(0.0, I1, 0.0); }
    if RIGID { return Soft(1.0, 0.0, 0.0); }
    var tau = 1.0;
    if step >= run.compress {
        tau = max(0.0, 1.0 - f32(step - run.compress) / f32(run.morph));
    }
    return Soft(1.0 - tau, tau * I1, tau);
}

fn cross2(a: vec2f, b: vec2f) -> f32 { return a.x * b.y - a.y * b.x; }

fn unit(angle: f32) -> vec2f { return vec2f(cos(angle), sin(angle)); }

// the angle's offset from the nearest multiple of `step`
fn fold(angle: f32, step: f32) -> f32 { return angle - step * round(angle / step); }

// four well-mixed words (Jarzynski and Olano, "Hash Functions for GPU Rendering", 2020)
fn pcg4d(seed: vec4u) -> vec4u {
    var v = seed * 1664525u + 1013904223u;
    v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
    v ^= v >> vec4u(16u);
    v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
    return v;
}

// three standard normals (Box-Muller)
fn normals(replica: u32, piece: u32, step: u32) -> vec3f {
    let h = vec4f(pcg4d(vec4u(replica, piece, step, run.seed)));
    let u = (h.xy + 1.0) * 2.3283064e-10;
    let r = sqrt(-2.0 * log(min(u, vec2f(1.0))));
    let a = 2.0 * PI * 2.3283064e-10 * h.zw;
    return vec3f(r.x * cos(a.x), r.x * sin(a.x), r.y * cos(a.y));
}

// the point of a core nearest an outside point, both from its centre: a point in the angular
// sector of an edge is nearest that edge
fn nearest(point: vec2f, theta: f32, scale: f32) -> vec2f {
    let a = atan2(point.y, point.x);
    let n = unit(a - fold(a - theta - NORMAL0, STEP));
    let t = vec2f(-n.y, n.x);
    return I1 * scale * n + clamp(dot(point, t), -0.5 * scale, 0.5 * scale) * t;
}

// gradient of the squared overlap of pieces a and b in the pose of a (x, y, theta)
fn pair_gradient(a: vec3f, b: vec3f, soft: Soft) -> vec3f {
    let d = b.xy - a.xy;
    let reach = 2.0 * (soft.scale * R1 + soft.pad);
    let d2 = dot(d, d);
    if d2 >= reach * reach { return vec3f(0.0); }
    let dist = sqrt(d2);
    if N == 0u || soft.scale == 0.0 {
        let u = select(vec2f(-1.0, 0.0), d / dist, dist > 0.0);
        return 2.0 * (reach - dist) * vec3f(u, 0.0);
    }
    let core = R1 * soft.scale;
    let phi = atan2(d.y, d.x);
    // offsets of the line of centres from the nearest edge normal of each piece
    let ea = fold(phi - a.z - NORMAL0, STEP);
    let eb = fold(phi + PI - b.z - NORMAL0, STEP);
    let gap = dist * cos(min(abs(ea), abs(eb))) - I1 * soft.scale - core * cos(fold(a.z - b.z + PI + 0.5 * STEP, STEP));
    if gap >= 2.0 * soft.pad { return vec3f(0.0); }
    // p holds the separating edge (outward normal u), q the vertex v nearest it; both from a's side
    let on_a = abs(ea) <= abs(eb);
    let angle = select(phi + PI - eb, phi - ea, on_a);
    let u = unit(angle);
    let q_theta = select(a.z, b.z, on_a);
    let v = core * unit(angle + PI - fold(angle + PI / 2.0 - q_theta, STEP));
    let pq = select(-d, d, on_a);
    let at = pq + v;
    if soft.pad > 0.0 && gap > 0.0 {
        let t = vec2f(-u.y, u.x);
        let along = dot(at, t);
        let half = 0.5 * soft.scale;
        if abs(along) > half {
            // the vertex is past the edge's end: the nearest features are that end and q's
            // outline, or the vertex and p's outline
            let p_theta = select(b.z, a.z, on_a);
            let end = I1 * soft.scale * u + half * sign(along) * t;
            let on_q = pq + nearest(end - pq, q_theta, soft.scale);
            let on_p = nearest(at, p_theta, soft.scale);
            var corner = end;
            var w = on_q - end;
            let w2 = at - on_p;
            if dot(w2, w2) < dot(w, w) { corner = on_p; w = w2; }
            let len = length(w);
            let depth = 2.0 * soft.pad - len;
            if depth <= 0.0 || len == 0.0 { return vec3f(0.0); }
            let n = w / len;
            if on_a { return 2.0 * depth * vec3f(n, cross2(corner, n)); }
            return -2.0 * depth * vec3f(n, cross2(corner + w - pq, n));
        }
    }
    let f = 2.0 * (2.0 * soft.pad - gap);
    if on_a { return f * vec3f(u, cross2(at, u)); }
    return -f * vec3f(u, cross2(v, u));
}

// gradient of the squared wall violations of one piece; w: the sum of the forces on the walls
fn wall_gradient(pose: vec3f, soft: Soft, wall: f32) -> vec4f {
    let r = length(pose.xy);
    let core = R1 * soft.scale;
    if r + core + soft.pad <= wall { return vec4f(0.0); }
    var g = vec4f(0.0);
    let poly = N != 0u && soft.scale > 0.0;
    let psi = select(0.0, atan2(pose.y, pose.x), r > 0.0);
    if M == 0u {
        if !poly {
            let f = 2.0 * (r + soft.pad - wall);
            return f * vec4f(unit(psi), 0.0, 1.0);
        }
        // the vertices outward from the one nearest the direction of the centre
        let first = psi + fold(pose.z + PI / 2.0 - psi, STEP);
        for (var side = 0u; side < 2u; side++) {
            for (var k = side; k <= (N - side) / 2u; k++) {
                let o = core * unit(first + select(-1.0, 1.0, side == 0u) * f32(k) * STEP);
                let at = pose.xy + o;
                let len = length(at);
                let depth = len + soft.pad - wall;
                if depth <= 0.0 { break; }
                let n = at / len;
                g += 2.0 * depth * vec4f(n, cross2(o, n), 1.0);
            }
        }
        return g;
    }
    // the walls outward from the one nearest the direction of the centre
    let offset = fold(psi + PI / 2.0, WALL_STEP);
    for (var side = 0u; side < 2u; side++) {
        for (var j = side; j <= (M - side) / 2u; j++) {
            let turn = select(-1.0, 1.0, side == 0u) * f32(j) * WALL_STEP;
            let height = r * cos(offset - turn) + soft.pad - wall;
            if height + core <= 0.0 { break; }
            let angle = psi - offset + turn;
            let n = unit(angle);
            if !poly {
                g += 2.0 * height * vec4f(n, 0.0, 1.0);
                continue;
            }
            // the vertices outward from the one nearest the wall
            let eta = fold(pose.z + PI / 2.0 - angle, STEP);
            for (var way = 0u; way < 2u; way++) {
                for (var k = way; k <= (N - way) / 2u; k++) {
                    let e = eta + select(-1.0, 1.0, way == 0u) * f32(k) * STEP;
                    let depth = height + core * cos(e);
                    if depth <= 0.0 { break; }
                    g += 2.0 * depth * vec4f(n, -core * sin(e), 1.0);
                }
            }
        }
    }
    return g;
}

@compute @workgroup_size(G * P)
fn main(@builtin(local_invocation_index) local: u32, @builtin(workgroup_id) group: vec3u) {
    let g = local / P;
    let i = local % P;
    let mates = g * P;
    let replica = group.x * G + g;
    let at = replica * STRIDE + 6u * i;
    let tail = replica * STRIDE + 6u * P;
    var pose = vec3f(state[at], state[at + 1u], state[at + 2u]);
    var speed = vec3f(state[at + 3u], state[at + 4u], state[at + 5u]);
    var size = state[tail];
    var size_speed = state[tail + 1u];
    var half = 0u;
    var rebuild = true;
    var listed = 0u;
    var over = false;
    var list_reach = 0.0;
    var origin = pose.xy;
    var slot = 0u;
    poses[local] = vec4f(pose, 0.0);
    for (var k = i; k < 3u; k += P) {
        atomicStore(&forces[k * G + g], 0u);
        atomicStore(&stale[k * G + g], 0u);
    }
    workgroupBarrier();

    for (var step = run.first; step < run.first + run.count; step++) {
        let soft = soft_at(step);
        let base = half * G * P + mates;
        // pressure and noise of this step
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

        if rebuild {
            origin = pose.xy;
            over = false;
            // a list that overflows is made again without skin: it holds for this step only
            for (var skin = min(SKIN + SKIN_NOISE * sigma, SKIN_MOST); ; skin = 0.0) {
                list_reach = 2.0 * (soft.scale * R1 + soft.pad) + skin;
                listed = 0u;
                var full = false;
                for (var j = 0u; j < P; j++) {
                    let d = poses[base + j].xy - pose.xy;
                    if j != i && dot(d, d) < list_reach * list_reach {
                        if listed == K { full = true; break; }
                        let word = local * (K / 2u) + listed / 2u;
                        if listed % 2u == 0u { lists[word] = j; } else { lists[word] |= j << 16u; }
                        listed++;
                    }
                }
                if !full || skin == 0.0 { break; }
                over = true;
            }
        }

        var gradient = vec3f(0.0);
        for (var k = 0u; k < listed; k++) {
            let word = lists[local * (K / 2u) + k / 2u];
            let j = select(word >> 16u, word & 0xffffu, k % 2u == 0u);
            gradient += pair_gradient(pose, poses[base + j].xyz, soft);
        }
        let wall = wall_gradient(pose, soft, size / UNIT * APOTHEM);
        gradient += wall.xyz;
        if wall.w > 0.0 { atomicAdd(&forces[slot * G + g], u32(min(wall.w * FORCE_ONE, 1.0e9))); }
        if N == 0u || soft.tau >= DISK_TAU { gradient.z = 0.0; }

        speed = MOMENTUM * speed - POSE_RATE * gradient;
        let v = length(speed.xy);
        if v > CAP { speed = vec3f(speed.xy * (CAP / v), speed.z); }
        speed.z = clamp(speed.z, -TURN_CAP, TURN_CAP);
        pose += speed;
        if sigma > 0.0 {
            let turn = select(1.5 * sigma / LENGTH, 0.0, N == 0u);
            pose += vec3f(sigma, sigma, turn) * normals(replica, i, step);
        }

        half = 1u - half;
        poses[half * G * P + local] = vec4f(pose, 0.0);
        // the list holds while no two pieces can have met that it does not name
        let next = soft_at(step + 1u);
        if over || 2.0 * distance(pose.xy, origin) + 2.0 * (next.scale * R1 + next.pad) > list_reach {
            atomicStore(&stale[slot * G + g], 1u);
        }
        workgroupBarrier();

        let push = f32(atomicLoad(&forces[slot * G + g])) / FORCE_ONE;
        rebuild = atomicLoad(&stale[slot * G + g]) != 0u;
        size_speed = MOMENTUM * size_speed - SIZE_RATE * (pressure - push * APOTHEM / UNIT);
        size_speed = clamp(size_speed, -CAP, CAP);
        if step < run.hold { size_speed = 0.0; }
        size += size_speed;
        if i == 0u {
            let old = (slot + 2u) % 3u;
            atomicStore(&forces[old * G + g], 0u);
            atomicStore(&stale[old * G + g], 0u);
        }
        slot = (slot + 1u) % 3u;
    }

    state[at] = pose.x;
    state[at + 1u] = pose.y;
    state[at + 2u] = pose.z;
    state[at + 3u] = speed.x;
    state[at + 4u] = speed.y;
    state[at + 5u] = speed.z;
    if i == 0u {
        state[tail] = size;
        state[tail + 1u] = size_speed;
    }
}
