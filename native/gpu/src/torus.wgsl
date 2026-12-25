// Regular polygons or disks on a flat torus: the dynamics of harden.wgsl, whose declarations and
// geometry come before this text, with the pieces' translates by the lattice in place of walls.
// Places are kept as shares of the two basis vectors b1 = (B.x, 0) and b2 = (B.y, B.z), so that the
// pieces move with the lattice.
//
// Written by torus.rs beside harden.wgsl's constants: FREE (the basis has a shape of its own; else
// it keeps SHAPE, that of size 1), FEW (a cell smaller than two pieces: look two translates out),
// WIDE (a cell of many pieces: another has one translate in reach, and lists of those are kept)

const TORUS_STRIDE = 6u * P + 6u;
const SUM_ONE = 262144.0;
var<workgroup> sums: array<atomic<i32>, 9u * G>;

// the way to the nearest translate, from its shares of the basis
fn nearest_translate(shares: vec2f, B: vec3f) -> vec2f {
    let d = shares - round(shares);
    let one = vec2f(d.x * B.x + d.y * B.y, d.y * B.z);
    // on a slanted basis it can be the next one over
    let e = d - vec2f(0.0, sign(d.y));
    let x = e.x - round(e.x + e.y * B.y / B.x);
    let two = vec2f(x * B.x + e.y * B.y, e.y * B.z);
    let y = d.x - round(d.x + d.y * B.y / B.x);
    let three = vec2f(y * B.x + d.y * B.y, d.y * B.z);
    let best = select(one, three, dot(three, three) < dot(one, one));
    return select(best, two, dot(two, two) < dot(best, best));
}

@compute @workgroup_size(G * P)
fn main(@builtin(local_invocation_index) local: u32, @builtin(workgroup_id) group: vec3u) {
    let g = local / P;
    let i = local % P;
    let replica = group.x * G + g;
    let base = replica * TORUS_STRIDE;
    let at = base + 6u * i;
    let tail = base + 6u * P;
    // shares of the basis, angle
    var place = vec3f(state[at], state[at + 1u], state[at + 2u]);
    var speed = vec3f(state[at + 3u], state[at + 4u], state[at + 5u]);
    var B = vec3f(state[tail], state[tail + 1u], state[tail + 2u]);
    var B_speed = vec3f(state[tail + 3u], state[tail + 4u], state[tail + 5u]);
    var half = 0u;
    var slot = 0u;
    var rebuild = true;
    var listed = 0u;
    var list_reach = 0.0;
    var moved = 0.0;
    if WIDE { for (var k = i; k < 3u; k += P) { atomicStore(&stale[k * G + g], 0u); } }
    poses[local] = vec4f(place, 0.0);
    for (var k = i; k < 9u; k += P) { atomicStore(&sums[k * G + g], 0); }
    workgroupBarrier();

    for (var step = run.first; step < run.first + run.count; step++) {
        let soft = soft_at(step);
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
        let old = half * G * P + g * P;
        let reach = 2.0 * (soft.scale * R1 + soft.pad);
        let me = vec3f(0.0, 0.0, place.z);
        var gradient = vec3f(0.0);
        // what the energy gains with b1.x, b2.x and b2.y
        var strain = vec3f(0.0);
        if WIDE {
            if rebuild {
                moved = 0.0;
                // a list that overflows is made again without skin: it holds for this step only
                for (var skin = min(SKIN + SKIN_NOISE * sigma, SKIN_MOST); ; skin = 0.0) {
                    list_reach = reach + skin;
                    listed = 0u;
                    var full = false;
                    for (var j = 0u; j < P; j++) {
                        if j == i { continue; }
                        let v = nearest_translate(poses[old + j].xy - place.xy, B);
                        if dot(v, v) < list_reach * list_reach {
                            if listed == K { full = true; break; }
                            let word = local * (K / 2u) + listed / 2u;
                            if listed % 2u == 0u { lists[word] = j; } else { lists[word] |= j << 16u; }
                            listed++;
                        }
                    }
                    if !full || skin == 0.0 { break; }
                }
            }
            for (var k = 0u; k < listed; k++) {
                let word = lists[local * (K / 2u) + k / 2u];
                let o = poses[old + select(word >> 16u, word & 0xffffu, k % 2u == 0u)];
                let v = nearest_translate(o.xy - place.xy, B);
                if dot(v, v) >= reach * reach { continue; }
                let h = pair_gradient(me, vec3f(v, o.z), soft);
                gradient += h;
                let s = vec2f((v.x - v.y / B.z * B.y) / B.x, v.y / B.z);
                strain -= 0.5 * vec3f(h.x * s.x, h.x * s.y, h.y * s.y);
            }
        }
        for (var j = 0u; j < P && !WIDE; j++) {
            let o = poses[old + j];
            var d = o.xy - place.xy;
            d -= round(d);
            let out = select(1, 2, FEW);
            for (var a = -out; a <= out; a++) {
                // in a wide cell only the translate on the other side can be as near
                if !FEW && a != 0 && f32(a) * d.x > 0.0 { continue; }
                for (var b = -out; b <= out; b++) {
                    if !FEW && b != 0 && f32(b) * d.y > 0.0 { continue; }
                    if j == i && a == 0 && b == 0 { continue; }
                    let s = d + vec2f(f32(a), f32(b));
                    let v = vec2f(s.x * B.x + s.y * B.y, s.y * B.z);
                    if dot(v, v) >= reach * reach { continue; }
                    let h = pair_gradient(me, vec3f(v, o.z), soft);
                    gradient += h;
                    // each of the two counts a half; the other feels the opposite
                    strain -= 0.5 * vec3f(h.x * s.x, h.x * s.y, h.y * s.y);
                }
            }
        }
        let sum = vec3i(clamp(strain, vec3f(-200.0), vec3f(200.0)) * SUM_ONE);
        for (var k = 0u; k < 3u; k++) { if sum[k] != 0 { atomicAdd(&sums[(3u * slot + k) * G + g], sum[k]); } }
        if N == 0u || soft.tau >= DISK_TAU { gradient.z = 0.0; }

        speed = MOMENTUM * speed - POSE_RATE * gradient;
        let l = length(speed.xy);
        if l > CAP { speed = vec3f(speed.xy * (CAP / l), speed.z); }
        speed.z = clamp(speed.z, -TURN_CAP, TURN_CAP);
        var by = speed;
        if sigma > 0.0 { by += normals(replica, i, step) * vec3f(sigma, sigma, select(1.5 * sigma / LENGTH, 0.0, N == 0u)); }
        let y = by.y / B.z;
        place += vec3f((by.x - y * B.y) / B.x, y, by.z);
        half = 1u - half;
        poses[half * G * P + local] = vec4f(place, 0.0);
        if WIDE {
            // the list holds while no two pieces can have met that it does not name: they move by
            // themselves and with the lattice
            moved += length(by.xy) + length(B_speed) * list_reach / min(B.x, B.z);
            let next = soft_at(step + 1u);
            if 2.0 * moved + 2.0 * (next.scale * R1 + next.pad) > list_reach { atomicStore(&stale[slot * G + g], 1u); }
        }
        workgroupBarrier();
        if WIDE { rebuild = atomicLoad(&stale[slot * G + g]) != 0u; }

        let total = vec3f(
            f32(atomicLoad(&sums[3u * slot * G + g])),
            f32(atomicLoad(&sums[(3u * slot + 1u) * G + g])),
            f32(atomicLoad(&sums[(3u * slot + 2u) * G + g]))) / SUM_ONE;
        // the score is the root of the cell's area (or the length L, whose basis is L SHAPE)
        if FREE {
            let area = sqrt(B.x * B.z);
            let slope = total + pressure * 0.5 * vec3f(B.z, 0.0, B.x) / area;
            B_speed = clamp(MOMENTUM * B_speed - SIZE_RATE * slope, vec3f(-CAP), vec3f(CAP));
        } else {
            let speed_l = MOMENTUM * dot(B_speed, SHAPE) / dot(SHAPE, SHAPE) - SIZE_RATE * (dot(total, SHAPE) + pressure);
            B_speed = clamp(speed_l, -CAP, CAP) * SHAPE;
        }
        if step < run.hold { B_speed = vec3f(0.0); }
        B += B_speed;
        B = vec3f(max(B.x, 0.3 * LENGTH), B.y, max(B.z, 0.3 * LENGTH));
        if i == 0u {
            for (var k = 0u; k < 3u; k++) { atomicStore(&sums[(3u * ((slot + 2u) % 3u) + k) * G + g], 0); }
            if WIDE { atomicStore(&stale[((slot + 2u) % 3u) * G + g], 0u); }
        }
        slot = (slot + 1u) % 3u;
    }

    state[at] = place.x; state[at + 1u] = place.y; state[at + 2u] = place.z;
    state[at + 3u] = speed.x; state[at + 4u] = speed.y; state[at + 5u] = speed.z;
    if i == 0u {
        for (var k = 0u; k < 3u; k++) { state[tail + k] = B[k]; state[tail + 3u + k] = B_speed[k]; }
    }
}
