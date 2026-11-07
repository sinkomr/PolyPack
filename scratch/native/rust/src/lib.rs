//! Rust port of c/repair.c (the shrink_repair objective) for wasm32-unknown-unknown, with the same
//! memory layout and exports. Every expression keeps the TypeScript's operation order; cos, sin
//! and atan2 are JavaScript's Math functions, imported.
#![allow(clippy::too_many_arguments)]

#[link(wasm_import_module = "Math")]
extern "C" {
    fn cos(x: f64) -> f64;
    fn sin(x: f64) -> f64;
    fn atan2(y: f64, x: f64) -> f64;
}

const PI: f64 = std::f64::consts::PI;

#[inline(always)]
fn jcos(x: f64) -> f64 {
    unsafe { cos(x) }
}
#[inline(always)]
fn jsin(x: f64) -> f64 {
    unsafe { sin(x) }
}

/// V8's Math.round.
#[inline(always)]
fn jround(x: f64) -> f64 {
    let c = x.ceil();
    if c - 0.5 > x {
        c - 1.0
    } else {
        c
    }
}

/// V8's Math.hypot of two arguments.
#[inline(always)]
fn jhypot(a: f64, b: f64) -> f64 {
    if a.is_nan() || b.is_nan() {
        if a.abs() == f64::INFINITY || b.abs() == f64::INFINITY {
            return f64::INFINITY;
        }
        return f64::NAN;
    }
    let x = a.abs();
    let y = b.abs();
    let max = if x > y { x } else { y };
    if max == f64::INFINITY {
        return max;
    }
    if max == 0.0 {
        return 0.0;
    }
    let mut sum = 0.0;
    let mut comp = 0.0;
    let n = x / max;
    let summand = n * n - comp;
    let pre = sum + summand;
    comp = (pre - sum) - summand;
    sum = pre;
    let n = y / max;
    let summand = n * n - comp;
    sum += summand;
    sum.sqrt() * max
}

extern "C" {
    static __heap_base: u8;
}
static mut HEAP_TOP: usize = 0;

#[no_mangle]
pub extern "C" fn sr_alloc(bytes: u32) -> u32 {
    unsafe {
        if HEAP_TOP == 0 {
            HEAP_TOP = &__heap_base as *const u8 as usize;
        }
        HEAP_TOP = (HEAP_TOP + 15) & !15;
        let at = HEAP_TOP;
        let end = at + bytes as usize;
        let have = core::arch::wasm32::memory_size(0) * 65536;
        if end > have {
            let pages = (end - have + 65535) / 65536;
            if core::arch::wasm32::memory_grow(0, pages) == usize::MAX {
                return 0;
            }
        }
        HEAP_TOP = end;
        at as u32
    }
}

const F_SIZE: usize = 0;
const F_ORIGIN: usize = 1;
const F_CELL: usize = 2;
const F_R: usize = 3;
const F_RIN: usize = 4;
const F_STEP: usize = 5;
const F_APOTHEM: usize = 6;
const F_DISK: usize = 7;
const F_RAW: usize = 8;
const F_VALUE: usize = 9;
const F_MAXDEPTH: usize = 10;
const F_PAIRCOUNT: usize = 11;
const F_TESTS: usize = 12;
const F_GX: usize = 13;
const F_GY: usize = 14;
const F_GT: usize = 15;
const F_AX: usize = 16;

struct Ctx {
    n: i32,
    m: i32,
    p: i32,
    g: i32,
    px: *const f64,
    py: *const f64,
    pt: *const f64,
    axes: *const f64,
    head: *const i32,
    next: *const i32,
    cell_of: *const i32,
    pair_w: *const f64,
    wall_w: *const f64,
    pair_i: *mut i32,
    pair_j: *mut i32,
    pair_d: *mut f64,
    wall_depth: *mut f64,
    wall_cos: *const f64,
    wall_sin: *const f64,
    wall_angle: *const f64,
    grad: *mut f64,
    f: *mut f64,
    r_big: f64,
    r: f64,
    step: f64,
}

#[inline(always)]
unsafe fn ld(at: u32) -> Ctx {
    let h = at as usize as *const i32;
    let ptr = |k: usize| *h.add(k) as u32 as usize;
    let f = ptr(21) as *mut f64;
    Ctx {
        n: *h.add(0),
        m: *h.add(1),
        p: *h.add(2),
        g: *h.add(3),
        px: ptr(4) as *const f64,
        py: ptr(5) as *const f64,
        pt: ptr(6) as *const f64,
        axes: ptr(7) as *const f64,
        head: ptr(8) as *const i32,
        next: ptr(9) as *const i32,
        cell_of: ptr(10) as *const i32,
        pair_w: ptr(11) as *const f64,
        wall_w: ptr(12) as *const f64,
        pair_i: ptr(13) as *mut i32,
        pair_j: ptr(14) as *mut i32,
        pair_d: ptr(15) as *mut f64,
        wall_depth: ptr(16) as *mut f64,
        wall_cos: ptr(17) as *const f64,
        wall_sin: ptr(18) as *const f64,
        wall_angle: ptr(19) as *const f64,
        grad: ptr(20) as *mut f64,
        f,
        r_big: *f.add(F_R),
        r: *f.add(F_RIN),
        step: *f.add(F_STEP),
    }
}

#[inline(always)]
fn offset(rel: f64, step: f64) -> f64 {
    let mut t = rel % step;
    if t < 0.0 {
        t += step;
    }
    if t > step / 2.0 {
        step - t
    } else {
        t
    }
}

#[inline(always)]
unsafe fn depth(c: &Ctx, xa: f64, ya: f64, ta: f64, ua: *const f64, xb: f64, yb: f64, tb: f64, ub: *const f64) -> f64 {
    let dx = xb - xa;
    let dy = yb - ya;
    if c.n == 0 {
        let d = 2.0 * c.r_big - jhypot(dx, dy);
        return if d > 0.0 { d } else { 0.0 };
    }
    let n = c.n as usize;
    let extra = PI + PI / c.n as f64;
    let ca = c.r + c.r_big * jcos(offset(ta - tb + extra, c.step));
    let mut best = f64::NEG_INFINITY;
    for k in 0..n {
        let s = dx * *ua.add(2 * k) + dy * *ua.add(2 * k + 1) - ca;
        if s >= 0.0 {
            return 0.0;
        }
        if s > best {
            best = s;
        }
    }
    let cb = c.r + c.r_big * jcos(offset(tb - ta + extra, c.step));
    for k in 0..n {
        let s = -(dx * *ub.add(2 * k) + dy * *ub.add(2 * k + 1)) - cb;
        if s >= 0.0 {
            return 0.0;
        }
        if s > best {
            best = s;
        }
    }
    -best
}

#[derive(Default, Clone, Copy)]
struct Grad {
    ax: f64,
    ay: f64,
    at: f64,
    bx: f64,
    by: f64,
    bt: f64,
}

#[inline(always)]
unsafe fn depth_gradient(
    c: &Ctx, xa: f64, ya: f64, ta: f64, ua: *const f64, xb: f64, yb: f64, tb: f64, ub: *const f64, g: &mut Grad,
) -> f64 {
    let dx = xb - xa;
    let dy = yb - ya;
    if c.n == 0 {
        let distance = jhypot(dx, dy);
        let ux = if distance == 0.0 { 1.0 } else { -dx / distance };
        let uy = if distance == 0.0 { 0.0 } else { -dy / distance };
        *g = Grad { ax: -ux, ay: -uy, at: 0.0, bx: ux, by: uy, bt: 0.0 };
        return 2.0 * c.r_big - distance;
    }
    let n = c.n as usize;
    let (r, rr, step) = (c.r, c.r_big, c.step);
    let extra = PI + PI / c.n as f64;
    let rel_a = ta - tb + extra;
    let rel_b = tb - ta + extra;
    let ca = r + rr * jcos(offset(rel_a, step));
    let cb = r + rr * jcos(offset(rel_b, step));
    let mut best = f64::NEG_INFINITY;
    let mut pass = 0;
    let mut edge = 0usize;
    for k in 0..n {
        let s = dx * *ua.add(2 * k) + dy * *ua.add(2 * k + 1) - ca;
        if s > best {
            best = s;
            edge = k;
        }
    }
    for k in 0..n {
        let s = -(dx * *ub.add(2 * k) + dy * *ub.add(2 * k + 1)) - cb;
        if s > best {
            best = s;
            pass = 1;
            edge = k;
        }
    }
    if !(best < 0.0) {
        return -best;
    }
    let u = if pass == 0 { ua } else { ub };
    let ux = *u.add(2 * edge);
    let uy = *u.add(2 * edge + 1);
    let qt = if pass == 0 { tb } else { ta };
    let rel = (if pass == 0 { rel_a } else { rel_b }) + edge as f64 * step;
    let vertex = jround(rel / step);
    let vertex_angle = qt + PI / 2.0 + vertex * step;
    let vx = rr * jcos(vertex_angle);
    let vy = rr * jsin(vertex_angle);
    let ddx = if pass == 0 { dx } else { -dx };
    let ddy = if pass == 0 { dy } else { -dy };
    let pt = (ddx + vx) * uy - (ddy + vy) * ux;
    let qtheta = vy * ux - vx * uy;
    if pass == 0 {
        *g = Grad { ax: ux, ay: uy, at: pt, bx: -ux, by: -uy, bt: qtheta };
    } else {
        *g = Grad { bx: ux, by: uy, bt: pt, ax: -ux, ay: -uy, at: qtheta };
    }
    -best
}

#[derive(Default)]
struct Walls {
    sum: f64,
    max: f64,
    wx: f64,
    wy: f64,
    wt: f64,
}

#[inline(always)]
unsafe fn walls(c: &Ctx, x: f64, y: f64, theta: f64, size: f64, gradient: bool) -> Walls {
    let mut w = Walls::default();
    let (n, m, rr, step) = (c.n, c.m, c.r_big, c.step);
    let limit = size * *c.f.add(F_APOTHEM);
    if m == 0 {
        let distance = jhypot(x, y);
        if distance + rr <= limit {
            return w;
        }
        let (mut px, mut py, mut ox, mut oy) = (x, y, 0.0, 0.0);
        if n != 0 {
            let a0 = theta + PI / 2.0;
            let vertex = jround(((if distance == 0.0 { 0.0 } else { atan2(y, x) }) - a0) / step);
            let angle = a0 + vertex * step;
            ox = rr * jcos(angle);
            oy = rr * jsin(angle);
            px += ox;
            py += oy;
        }
        let reach = jhypot(px, py);
        let d = reach + (if n == 0 { *c.f.add(F_DISK) } else { 0.0 }) - limit;
        if !(d > 0.0) {
            return w;
        }
        w.sum = d * d;
        w.max = d;
        if gradient {
            let ux = if reach == 0.0 { 1.0 } else { px / reach };
            let uy = if reach == 0.0 { 0.0 } else { py / reach };
            w.wx = 2.0 * d * ux;
            w.wy = 2.0 * d * uy;
            w.wt = 2.0 * d * (ox * uy - oy * ux);
        }
        return w;
    }
    let a0 = theta + PI / 2.0;
    for j in 0..m as usize {
        let wx = *c.wall_cos.add(j);
        let wy = *c.wall_sin.add(j);
        let h = x * wx + y * wy;
        if h + rr <= limit {
            continue;
        }
        let (d, ox, oy);
        if n == 0 {
            d = h + *c.f.add(F_DISK) - limit;
            ox = 0.0;
            oy = 0.0;
        } else {
            let vertex = jround((*c.wall_angle.add(j) - a0) / step);
            let angle = a0 + vertex * step;
            ox = rr * jcos(angle);
            oy = rr * jsin(angle);
            d = h + ox * wx + oy * wy - limit;
        }
        if !(d > 0.0) {
            continue;
        }
        w.sum += d * d;
        if d > w.max {
            w.max = d;
        }
        if gradient {
            w.wx += 2.0 * d * wx;
            w.wy += 2.0 * d * wy;
            w.wt += 2.0 * d * (ox * wy - oy * wx);
        }
    }
    w
}

#[inline(always)]
unsafe fn cell_index(c: &Ctx, x: f64, y: f64) -> i32 {
    let g = c.g;
    let fx = ((x - *c.f.add(F_ORIGIN)) / *c.f.add(F_CELL)).floor();
    let fy = ((y - *c.f.add(F_ORIGIN)) / *c.f.add(F_CELL)).floor();
    let cx = if !(fx >= 0.0) { 0 } else if fx >= g as f64 { g - 1 } else { fx as i32 };
    let cy = if !(fy >= 0.0) { 0 } else if fy >= g as f64 { g - 1 } else { fy as i32 };
    cy * g + cx
}

#[no_mangle]
pub unsafe extern "C" fn sr_evaluate(at: u32, gradient: i32) -> f64 {
    let c = ld(at);
    let (p, g, n) = (c.p as usize, c.g, c.n as usize);
    let gr = c.grad;
    let grad = gradient != 0;
    if grad {
        for k in 0..3 * p {
            *gr.add(k) = 0.0;
        }
    }
    let mut count = 0usize;
    let reach2 = 4.0 * c.r_big * c.r_big;
    for i in 0..p {
        let ax = *c.px.add(i);
        let ay = *c.py.add(i);
        let cell = *c.cell_of.add(i);
        let cx = cell % g;
        let cy = (cell - cx) / g;
        for gy in (cy - 1).max(0)..=(cy + 1).min(g - 1) {
            for gx in (cx - 1).max(0)..=(cx + 1).min(g - 1) {
                let mut j = *c.head.add((gy * g + gx) as usize);
                while j >= 0 {
                    let ju = j as usize;
                    if ju > i {
                        let dx = ax - *c.px.add(ju);
                        let dy = ay - *c.py.add(ju);
                        if dx * dx + dy * dy <= reach2 {
                            *c.pair_i.add(count) = i as i32;
                            *c.pair_j.add(count) = j;
                            count += 1;
                        }
                    }
                    j = *c.next.add(ju);
                }
            }
        }
    }
    let (mut value, mut raw, mut deepest) = (0.0f64, 0.0f64, 0.0f64);
    let mut d6 = Grad::default();
    for k in 0..count {
        let i = *c.pair_i.add(k) as usize;
        let j = *c.pair_j.add(k) as usize;
        let ua = c.axes.add(2 * n * i);
        let ub = c.axes.add(2 * n * j);
        let (xa, ya, ta) = (*c.px.add(i), *c.py.add(i), *c.pt.add(i));
        let (xb, yb, tb) = (*c.px.add(j), *c.py.add(j), *c.pt.add(j));
        let d = if grad {
            depth_gradient(&c, xa, ya, ta, ua, xb, yb, tb, ub, &mut d6)
        } else {
            depth(&c, xa, ya, ta, ua, xb, yb, tb, ub)
        };
        *c.pair_d.add(k) = d;
        if !(d > 0.0) {
            continue;
        }
        let w = *c.pair_w.add(i * p + j);
        raw += d * d;
        value += w * d * d;
        if d > deepest {
            deepest = d;
        }
        if grad {
            let f = 2.0 * w * d;
            *gr.add(3 * i) += f * d6.ax;
            *gr.add(3 * i + 1) += f * d6.ay;
            *gr.add(3 * i + 2) += f * d6.at;
            *gr.add(3 * j) += f * d6.bx;
            *gr.add(3 * j + 1) += f * d6.by;
            *gr.add(3 * j + 2) += f * d6.bt;
        }
    }
    let size = *c.f.add(F_SIZE);
    for i in 0..p {
        let w = walls(&c, *c.px.add(i), *c.py.add(i), *c.pt.add(i), size, grad);
        *c.wall_depth.add(i) = w.max;
        if w.sum == 0.0 {
            continue;
        }
        let v = *c.wall_w.add(i);
        raw += w.sum;
        value += v * w.sum;
        if w.max > deepest {
            deepest = w.max;
        }
        if grad {
            *gr.add(3 * i) += v * w.wx;
            *gr.add(3 * i + 1) += v * w.wy;
            *gr.add(3 * i + 2) += v * w.wt;
        }
    }
    *c.f.add(F_RAW) = raw;
    *c.f.add(F_VALUE) = value;
    *c.f.add(F_MAXDEPTH) = deepest;
    *c.f.add(F_PAIRCOUNT) = count as f64;
    value
}

#[no_mangle]
pub unsafe extern "C" fn sr_piece_loss(at: u32, i: i32, x: f64, y: f64, theta: f64, axes_at: u32, cutoff: f64) -> f64 {
    let c = ld(at);
    let axes = axes_at as usize as *const f64;
    let (g, p, n) = (c.g, c.p, c.n as usize);
    let w = walls(&c, x, y, theta, *c.f.add(F_SIZE), false);
    let mut loss = *c.wall_w.add(i as usize) * w.sum;
    *c.f.add(F_TESTS) = 0.0;
    if loss >= cutoff {
        return loss;
    }
    let reach2 = 4.0 * c.r_big * c.r_big;
    let cell = cell_index(&c, x, y);
    let cx = cell % g;
    let cy = (cell - cx) / g;
    let mut tests = 0;
    for gy in (cy - 1).max(0)..=(cy + 1).min(g - 1) {
        for gx in (cx - 1).max(0)..=(cx + 1).min(g - 1) {
            let mut j = *c.head.add((gy * g + gx) as usize);
            while j >= 0 {
                let ju = j as usize;
                let nj = *c.next.add(ju);
                if j != i {
                    let dx = x - *c.px.add(ju);
                    let dy = y - *c.py.add(ju);
                    if !(dx * dx + dy * dy > reach2) {
                        tests += 1;
                        let d = depth(&c, x, y, theta, axes, *c.px.add(ju), *c.py.add(ju), *c.pt.add(ju), c.axes.add(2 * n * ju));
                        if d > 0.0 {
                            let key = if i < j { i * p + j } else { j * p + i };
                            loss += *c.pair_w.add(key as usize) * d * d;
                            if loss >= cutoff {
                                *c.f.add(F_TESTS) = tests as f64;
                                return loss;
                            }
                        }
                    }
                }
                j = nj;
            }
        }
    }
    *c.f.add(F_TESTS) = tests as f64;
    loss
}

#[no_mangle]
pub unsafe extern "C" fn sr_piece_gradient(at: u32, i: i32, x: f64, y: f64, theta: f64, axes_at: u32) -> f64 {
    let c = ld(at);
    let axes = axes_at as usize as *const f64;
    let (g, p, n) = (c.g, c.p, c.n as usize);
    let w = walls(&c, x, y, theta, *c.f.add(F_SIZE), true);
    let v = *c.wall_w.add(i as usize);
    let mut loss = v * w.sum;
    let (mut g0, mut g1, mut g2) = (v * w.wx, v * w.wy, v * w.wt);
    let reach2 = 4.0 * c.r_big * c.r_big;
    let cell = cell_index(&c, x, y);
    let cx = cell % g;
    let cy = (cell - cx) / g;
    let mut tests = 0;
    let mut gr = Grad::default();
    for gy in (cy - 1).max(0)..=(cy + 1).min(g - 1) {
        for gx in (cx - 1).max(0)..=(cx + 1).min(g - 1) {
            let mut j = *c.head.add((gy * g + gx) as usize);
            while j >= 0 {
                let ju = j as usize;
                let nj = *c.next.add(ju);
                if j != i {
                    let dx = x - *c.px.add(ju);
                    let dy = y - *c.py.add(ju);
                    if !(dx * dx + dy * dy > reach2) {
                        tests += 1;
                        let d = depth_gradient(&c, x, y, theta, axes, *c.px.add(ju), *c.py.add(ju), *c.pt.add(ju), c.axes.add(2 * n * ju), &mut gr);
                        if d > 0.0 {
                            let key = if i < j { i * p + j } else { j * p + i };
                            let wt = *c.pair_w.add(key as usize);
                            loss += wt * d * d;
                            g0 += 2.0 * wt * d * gr.ax;
                            g1 += 2.0 * wt * d * gr.ay;
                            g2 += 2.0 * wt * d * gr.at;
                        }
                    }
                }
                j = nj;
            }
        }
    }
    *c.f.add(F_GX) = g0;
    *c.f.add(F_GY) = g1;
    *c.f.add(F_GT) = g2;
    *c.f.add(F_TESTS) = tests as f64;
    loss
}

#[no_mangle]
pub unsafe extern "C" fn sr_pair(at: u32, xa: f64, ya: f64, ta: f64, ua_at: u32, xb: f64, yb: f64, tb: f64, ub_at: u32) -> f64 {
    let c = ld(at);
    let mut g = Grad::default();
    let d = depth_gradient(&c, xa, ya, ta, ua_at as usize as *const f64, xb, yb, tb, ub_at as usize as *const f64, &mut g);
    let f = c.f;
    *f.add(F_AX) = g.ax;
    *f.add(F_AX + 1) = g.ay;
    *f.add(F_AX + 2) = g.at;
    *f.add(F_AX + 3) = g.bx;
    *f.add(F_AX + 4) = g.by;
    *f.add(F_AX + 5) = g.bt;
    d
}
