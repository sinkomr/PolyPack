// Overlap objective of the shrink_repair method (packages/solver/src/methods/shrink_repair/
// kernel.ts and repair.ts: evaluate, pieceLoss, pieceGradient), in C for WebAssembly and for a
// native addon. Every expression keeps the TypeScript's operation order, so that with the same
// cos/sin/atan2 the results are bitwise equal: in WebAssembly cos, sin and atan2 are imported from
// JavaScript's Math, hypot and round follow V8's definitions below, and fmod is exact.
// Build with -ffp-contract=off: a fused multiply-add rounds once where JavaScript rounds twice.
//
// Memory: the caller lays out every array (see repair-wasm.ts) and passes one context offset.
// All addresses are byte offsets from BASE (0 in WebAssembly linear memory, the start of the
// shared ArrayBuffer natively).

#include <stdint.h>

#ifdef __wasm__
__attribute__((import_module("Math"), import_name("cos"))) double js_cos(double);
__attribute__((import_module("Math"), import_name("sin"))) double js_sin(double);
__attribute__((import_module("Math"), import_name("atan2"))) double js_atan2(double, double);
#define BASE ((char *)0)
#define EXPORT(name) __attribute__((export_name(#name)))
static double js_fmod(double x, double y);
#else
#include <math.h>
#define js_cos cos
#define js_sin sin
#define js_atan2 atan2
#define js_fmod fmod
char *BASE;
#define EXPORT(name)
#endif

#define PI 3.141592653589793

static inline double fabs_(double x) { return __builtin_fabs(x); }
static inline double sqrt_(double x) { return __builtin_sqrt(x); }
static inline double ceil_(double x) { return __builtin_ceil(x); }
static inline double floor_(double x) { return __builtin_floor(x); }

// V8's Math.round: the ceiling, minus one when that is more than half above x.
static inline double js_round(double x) {
  double c = ceil_(x);
  return c - 0.5 > x ? c - 1.0 : c;
}

// V8's Math.hypot of two arguments: normalise by the largest, Kahan-sum the squares.
static inline double js_hypot(double a, double b) {
  if (a != a || b != b) {
    if (fabs_(a) == __builtin_inf() || fabs_(b) == __builtin_inf()) return __builtin_inf();
    return __builtin_nan("");
  }
  double x = fabs_(a), y = fabs_(b);
  double max = x > y ? x : y;
  if (max == __builtin_inf()) return max;
  if (max == 0) return 0;
  double sum = 0, comp = 0;
  double n = x / max;
  double summand = n * n - comp;
  double pre = sum + summand;
  comp = (pre - sum) - summand;
  sum = pre;
  n = y / max;
  summand = n * n - comp;
  pre = sum + summand;
  sum = pre;
  return sqrt_(sum) * max;
}

#ifdef __wasm__
// musl's fmod: exact, so equal to JavaScript's % on doubles.
static double js_fmod(double x, double y) {
  union { double f; uint64_t i; } ux = {x}, uy = {y};
  int ex = ux.i >> 52 & 0x7ff;
  int ey = uy.i >> 52 & 0x7ff;
  int sx = ux.i >> 63;
  uint64_t i;
  uint64_t uxi = ux.i;
  if (uy.i << 1 == 0 || y != y || ex == 0x7ff) return (x * y) / (x * y);
  if (uxi << 1 <= uy.i << 1) {
    if (uxi << 1 == uy.i << 1) return 0 * x;
    return x;
  }
  if (!ex) {
    for (i = uxi << 12; i >> 63 == 0; ex--, i <<= 1);
    uxi <<= -ex + 1;
  } else {
    uxi &= -1ULL >> 12;
    uxi |= 1ULL << 52;
  }
  if (!ey) {
    for (i = uy.i << 12; i >> 63 == 0; ey--, i <<= 1);
    uy.i <<= -ey + 1;
  } else {
    uy.i &= -1ULL >> 12;
    uy.i |= 1ULL << 52;
  }
  for (; ex > ey; ex--) {
    i = uxi - uy.i;
    if (i >> 63 == 0) {
      if (i == 0) return 0 * x;
      uxi = i;
    }
    uxi <<= 1;
  }
  i = uxi - uy.i;
  if (i >> 63 == 0) {
    if (i == 0) return 0 * x;
    uxi = i;
  }
  for (; uxi >> 52 == 0; uxi <<= 1, ex--);
  if (ex > 0) {
    uxi -= 1ULL << 52;
    uxi |= (uint64_t)ex << 52;
  } else {
    uxi >>= -ex + 1;
  }
  uxi |= (uint64_t)sx << 63;
  ux.i = uxi;
  return ux.f;
}

// Bump allocator over linear memory, for the caller's layout.
extern unsigned char __heap_base;
static uintptr_t heap_top = 0;
EXPORT(sr_alloc) uint32_t sr_alloc(uint32_t bytes) {
  if (!heap_top) heap_top = (uintptr_t)&__heap_base;
  heap_top = (heap_top + 15) & ~(uintptr_t)15;
  uintptr_t at = heap_top;
  uintptr_t end = at + bytes;
  uintptr_t have = __builtin_wasm_memory_size(0) * 65536;
  if (end > have) {
    uintptr_t pages = (end - have + 65535) / 65536;
    if (__builtin_wasm_memory_grow(0, pages) == (uintptr_t)-1) return 0;
  }
  heap_top = end;
  return (uint32_t)at;
}
EXPORT(sr_reset) void sr_reset(void) { heap_top = 0; }
#endif

// Context: int32 header followed by offsets of the arrays.
enum {
  C_N, C_M, C_P, C_G,
  C_PX, C_PY, C_PT, C_AXES, C_HEAD, C_NEXT, C_CELLOF,
  C_PAIRW, C_WALLW, C_PAIRI, C_PAIRJ, C_PAIRD, C_WALLDEPTH,
  C_WALLCOS, C_WALLSIN, C_WALLANGLE, C_GRAD, C_F,
};
// Doubles of the F block: inputs then outputs.
enum {
  F_SIZE, F_ORIGIN, F_CELL, F_R, F_RIN, F_STEP, F_APOTHEM, F_DISK,
  F_RAW, F_VALUE, F_MAXDEPTH, F_PAIRCOUNT, F_TESTS, F_GX, F_GY, F_GT,
  F_AX, F_AY, F_AT, F_BX, F_BY, F_BT,
};

typedef struct {
  int N, M, P, G;
  const double *px, *py, *pt, *axes;
  const int32_t *head, *next, *cellOf;
  const double *pairW, *wallW;
  int32_t *pairI, *pairJ;
  double *pairD, *wallDepth;
  const double *wallCos, *wallSin, *wallAngle;
  double *grad, *f;
  double R, r, step;
} Ctx;

static inline Ctx load(uint32_t at) {
  const int32_t *h = (const int32_t *)(BASE + at);
  Ctx c;
  c.N = h[C_N];
  c.M = h[C_M];
  c.P = h[C_P];
  c.G = h[C_G];
  c.px = (const double *)(BASE + h[C_PX]);
  c.py = (const double *)(BASE + h[C_PY]);
  c.pt = (const double *)(BASE + h[C_PT]);
  c.axes = (const double *)(BASE + h[C_AXES]);
  c.head = (const int32_t *)(BASE + h[C_HEAD]);
  c.next = (const int32_t *)(BASE + h[C_NEXT]);
  c.cellOf = (const int32_t *)(BASE + h[C_CELLOF]);
  c.pairW = (const double *)(BASE + h[C_PAIRW]);
  c.wallW = (const double *)(BASE + h[C_WALLW]);
  c.pairI = (int32_t *)(BASE + h[C_PAIRI]);
  c.pairJ = (int32_t *)(BASE + h[C_PAIRJ]);
  c.pairD = (double *)(BASE + h[C_PAIRD]);
  c.wallDepth = (double *)(BASE + h[C_WALLDEPTH]);
  c.wallCos = (const double *)(BASE + h[C_WALLCOS]);
  c.wallSin = (const double *)(BASE + h[C_WALLSIN]);
  c.wallAngle = (const double *)(BASE + h[C_WALLANGLE]);
  c.grad = (double *)(BASE + h[C_GRAD]);
  c.f = (double *)(BASE + h[C_F]);
  c.R = c.f[F_R];
  c.r = c.f[F_RIN];
  c.step = c.f[F_STEP];
  return c;
}

static inline double offset(double rel, double step) {
  double t = js_fmod(rel, step);
  if (t < 0) t += step;
  return t > step / 2 ? step - t : t;
}

// Kernel.depth
static inline double depth(const Ctx *c, double xa, double ya, double ta, const double *ua, double xb, double yb,
                           double tb, const double *ub) {
  double dx = xb - xa;
  double dy = yb - ya;
  if (c->N == 0) {
    double d = 2 * c->R - js_hypot(dx, dy);
    return d > 0 ? d : 0;
  }
  int N = c->N;
  double r = c->r, R = c->R, step = c->step;
  double extra = PI + PI / N;
  double ca = r + R * js_cos(offset(ta - tb + extra, step));
  double best = -__builtin_inf();
  for (int k = 0; k < N; k++) {
    double s = dx * ua[2 * k] + dy * ua[2 * k + 1] - ca;
    if (s >= 0) return 0;
    if (s > best) best = s;
  }
  double cb = r + R * js_cos(offset(tb - ta + extra, step));
  for (int k = 0; k < N; k++) {
    double s = -(dx * ub[2 * k] + dy * ub[2 * k + 1]) - cb;
    if (s >= 0) return 0;
    if (s > best) best = s;
  }
  return -best;
}

typedef struct {
  double ax, ay, at, bx, by, bt;
} Grad;

// Kernel.depthGradient
static inline double depthGradient(const Ctx *c, double xa, double ya, double ta, const double *ua, double xb,
                                   double yb, double tb, const double *ub, Grad *g) {
  double dx = xb - xa;
  double dy = yb - ya;
  if (c->N == 0) {
    double distance = js_hypot(dx, dy);
    double ux = distance == 0 ? 1 : -dx / distance;
    double uy = distance == 0 ? 0 : -dy / distance;
    g->ax = -ux;
    g->ay = -uy;
    g->at = 0;
    g->bx = ux;
    g->by = uy;
    g->bt = 0;
    return 2 * c->R - distance;
  }
  int N = c->N;
  double r = c->r, R = c->R, step = c->step;
  double extra = PI + PI / N;
  double relA = ta - tb + extra;
  double relB = tb - ta + extra;
  double ca = r + R * js_cos(offset(relA, step));
  double cb = r + R * js_cos(offset(relB, step));
  double best = -__builtin_inf();
  int pass = 0, edge = 0;
  for (int k = 0; k < N; k++) {
    double s = dx * ua[2 * k] + dy * ua[2 * k + 1] - ca;
    if (s > best) {
      best = s;
      edge = k;
    }
  }
  for (int k = 0; k < N; k++) {
    double s = -(dx * ub[2 * k] + dy * ub[2 * k + 1]) - cb;
    if (s > best) {
      best = s;
      pass = 1;
      edge = k;
    }
  }
  if (!(best < 0)) return -best;
  double ux = pass == 0 ? ua[2 * edge] : ub[2 * edge];
  double uy = pass == 0 ? ua[2 * edge + 1] : ub[2 * edge + 1];
  double qt = pass == 0 ? tb : ta;
  double rel = (pass == 0 ? relA : relB) + edge * step;
  double vertex = js_round(rel / step);
  double vertexAngle = qt + PI / 2 + vertex * step;
  double vx = R * js_cos(vertexAngle);
  double vy = R * js_sin(vertexAngle);
  double ddx = pass == 0 ? dx : -dx;
  double ddy = pass == 0 ? dy : -dy;
  double pt = (ddx + vx) * uy - (ddy + vy) * ux;
  double qtheta = vy * ux - vx * uy;
  if (pass == 0) {
    g->ax = ux;
    g->ay = uy;
    g->at = pt;
    g->bx = -ux;
    g->by = -uy;
    g->bt = qtheta;
  } else {
    g->bx = ux;
    g->by = uy;
    g->bt = pt;
    g->ax = -ux;
    g->ay = -uy;
    g->at = qtheta;
  }
  return -best;
}

typedef struct {
  double sum, max, wx, wy, wt;
} Walls;

// Kernel.walls
static inline void walls(const Ctx *c, double x, double y, double theta, double size, int gradient, Walls *w) {
  w->sum = 0;
  w->max = 0;
  w->wx = 0;
  w->wy = 0;
  w->wt = 0;
  int N = c->N, M = c->M;
  double R = c->R, step = c->step;
  double limit = size * c->f[F_APOTHEM];
  if (M == 0) {
    double distance = js_hypot(x, y);
    if (distance + R <= limit) return;
    double px = x, py = y, ox = 0, oy = 0;
    if (N != 0) {
      double a0 = theta + PI / 2;
      double vertex = js_round(((distance == 0 ? 0 : js_atan2(y, x)) - a0) / step);
      double angle = a0 + vertex * step;
      ox = R * js_cos(angle);
      oy = R * js_sin(angle);
      px += ox;
      py += oy;
    }
    double reach = js_hypot(px, py);
    double d = reach + (N == 0 ? c->f[F_DISK] : 0) - limit;
    if (!(d > 0)) return;
    w->sum = d * d;
    w->max = d;
    if (gradient) {
      double ux = reach == 0 ? 1 : px / reach;
      double uy = reach == 0 ? 0 : py / reach;
      w->wx = 2 * d * ux;
      w->wy = 2 * d * uy;
      w->wt = 2 * d * (ox * uy - oy * ux);
    }
    return;
  }
  double a0 = theta + PI / 2;
  for (int j = 0; j < M; j++) {
    double wx = c->wallCos[j];
    double wy = c->wallSin[j];
    double h = x * wx + y * wy;
    if (h + R <= limit) continue;
    double d, ox = 0, oy = 0;
    if (N == 0)
      d = h + c->f[F_DISK] - limit;
    else {
      double vertex = js_round((c->wallAngle[j] - a0) / step);
      double angle = a0 + vertex * step;
      ox = R * js_cos(angle);
      oy = R * js_sin(angle);
      d = h + ox * wx + oy * wy - limit;
    }
    if (!(d > 0)) continue;
    w->sum += d * d;
    if (d > w->max) w->max = d;
    if (gradient) {
      w->wx += 2 * d * wx;
      w->wy += 2 * d * wy;
      w->wt += 2 * d * (ox * wy - oy * wx);
    }
  }
}

// RepairState.cellIndex
static inline int cellIndex(const Ctx *c, double x, double y) {
  int G = c->G;
  double fx = floor_((x - c->f[F_ORIGIN]) / c->f[F_CELL]);
  double fy = floor_((y - c->f[F_ORIGIN]) / c->f[F_CELL]);
  int cx, cy;
  if (!(fx >= 0)) cx = 0;
  else if (fx >= G) cx = G - 1;
  else cx = (int)fx;
  if (!(fy >= 0)) cy = 0;
  else if (fy >= G) cy = G - 1;
  else cy = (int)fy;
  return cy * G + cx;
}

// RepairState.evaluate (with collectPairs). Writes the gradient (3P) when asked, the pair list
// with depths, the wall depths and F_RAW, F_VALUE, F_MAXDEPTH, F_PAIRCOUNT.
#ifdef FORTRAN_EVAL
// The Fortran build (fortran/repair.f90) evaluates the whole objective.
double sr_evaluate_f(int N, int M, int P, int G, const double *px, const double *py, const double *pt,
                     const double *axes, const int32_t *head, const int32_t *next, const int32_t *cellOf,
                     const double *pairW, const double *wallW, int32_t *pairI, int32_t *pairJ, double *pairD,
                     double *wallDepth, const double *wallCos, const double *wallSin, const double *wallAngle,
                     double *grad, double *f, int gradient);
double sr_evaluate(uint32_t at, int gradient) {
  Ctx c = load(at);
  return sr_evaluate_f(c.N, c.M, c.P, c.G, c.px, c.py, c.pt, c.axes, c.head, c.next, c.cellOf, c.pairW, c.wallW,
                       c.pairI, c.pairJ, c.pairD, c.wallDepth, c.wallCos, c.wallSin, c.wallAngle, c.grad, c.f,
                       gradient);
}
#define sr_evaluate sr_evaluate_c
#endif
EXPORT(sr_evaluate) double sr_evaluate(uint32_t at, int gradient) {
  Ctx c = load(at);
  int P = c.P, G = c.G, N = c.N;
  double *g = c.grad;
  if (gradient)
    for (int k = 0; k < 3 * P; k++) g[k] = 0;
  int count = 0;
  double R = c.R;
  double reach2 = 4 * R * R;
  for (int i = 0; i < P; i++) {
    double ax = c.px[i], ay = c.py[i];
    int cell = c.cellOf[i];
    int cx = cell % G;
    int cy = (cell - cx) / G;
    int gy0 = cy - 1 > 0 ? cy - 1 : 0, gy1 = cy + 1 < G - 1 ? cy + 1 : G - 1;
    int gx0 = cx - 1 > 0 ? cx - 1 : 0, gx1 = cx + 1 < G - 1 ? cx + 1 : G - 1;
    for (int gy = gy0; gy <= gy1; gy++)
      for (int gx = gx0; gx <= gx1; gx++)
        for (int j = c.head[gy * G + gx]; j >= 0; j = c.next[j]) {
          if (j <= i) continue;
          double dx = ax - c.px[j];
          double dy = ay - c.py[j];
          if (dx * dx + dy * dy <= reach2) {
            c.pairI[count] = i;
            c.pairJ[count] = j;
            count++;
          }
        }
  }
  double value = 0, raw = 0, deepest = 0;
  Grad gr;
  const double *axes = c.axes;
  for (int k = 0; k < count; k++) {
    int i = c.pairI[k], j = c.pairJ[k];
    const double *ua = axes + 2 * N * i, *ub = axes + 2 * N * j;
    double d = gradient ? depthGradient(&c, c.px[i], c.py[i], c.pt[i], ua, c.px[j], c.py[j], c.pt[j], ub, &gr)
                        : depth(&c, c.px[i], c.py[i], c.pt[i], ua, c.px[j], c.py[j], c.pt[j], ub);
    c.pairD[k] = d;
    if (!(d > 0)) continue;
    double w = c.pairW[i * P + j];
    raw += d * d;
    value += w * d * d;
    if (d > deepest) deepest = d;
    if (gradient) {
      double f = 2 * w * d;
      g[3 * i] += f * gr.ax;
      g[3 * i + 1] += f * gr.ay;
      g[3 * i + 2] += f * gr.at;
      g[3 * j] += f * gr.bx;
      g[3 * j + 1] += f * gr.by;
      g[3 * j + 2] += f * gr.bt;
    }
  }
  double size = c.f[F_SIZE];
  Walls w;
  for (int i = 0; i < P; i++) {
    walls(&c, c.px[i], c.py[i], c.pt[i], size, gradient, &w);
    c.wallDepth[i] = w.max;
    if (w.sum == 0) continue;
    double v = c.wallW[i];
    raw += w.sum;
    value += v * w.sum;
    if (w.max > deepest) deepest = w.max;
    if (gradient) {
      g[3 * i] += v * w.wx;
      g[3 * i + 1] += v * w.wy;
      g[3 * i + 2] += v * w.wt;
    }
  }
  c.f[F_RAW] = raw;
  c.f[F_VALUE] = value;
  c.f[F_MAXDEPTH] = deepest;
  c.f[F_PAIRCOUNT] = count;
  return value;
}

// RepairState.pieceLoss. `axes` is the byte offset of the candidate's normals. Sets F_TESTS.
EXPORT(sr_piece_loss)
double sr_piece_loss(uint32_t at, int i, double x, double y, double theta, uint32_t axesAt, double cutoff) {
  Ctx c = load(at);
  const double *axes = (const double *)(BASE + axesAt);
  int G = c.G, P = c.P, N = c.N;
  Walls w;
  walls(&c, x, y, theta, c.f[F_SIZE], 0, &w);
  double loss = c.wallW[i] * w.sum;
  c.f[F_TESTS] = 0;
  if (loss >= cutoff) return loss;
  double R = c.R;
  double reach2 = 4 * R * R;
  int cell = cellIndex(&c, x, y);
  int cx = cell % G;
  int cy = (cell - cx) / G;
  int tests = 0;
  int gy0 = cy - 1 > 0 ? cy - 1 : 0, gy1 = cy + 1 < G - 1 ? cy + 1 : G - 1;
  int gx0 = cx - 1 > 0 ? cx - 1 : 0, gx1 = cx + 1 < G - 1 ? cx + 1 : G - 1;
  for (int gy = gy0; gy <= gy1; gy++)
    for (int gx = gx0; gx <= gx1; gx++)
      for (int j = c.head[gy * G + gx]; j >= 0; j = c.next[j]) {
        if (j == i) continue;
        double dx = x - c.px[j];
        double dy = y - c.py[j];
        if (dx * dx + dy * dy > reach2) continue;
        tests++;
        double d = depth(&c, x, y, theta, axes, c.px[j], c.py[j], c.pt[j], c.axes + 2 * N * j);
        if (!(d > 0)) continue;
        loss += c.pairW[i < j ? i * P + j : j * P + i] * d * d;
        if (loss >= cutoff) {
          c.f[F_TESTS] = tests;
          return loss;
        }
      }
  c.f[F_TESTS] = tests;
  return loss;
}

// RepairState.pieceGradient: loss, gradient in F_GX..F_GT, F_TESTS.
EXPORT(sr_piece_gradient)
double sr_piece_gradient(uint32_t at, int i, double x, double y, double theta, uint32_t axesAt) {
  Ctx c = load(at);
  const double *axes = (const double *)(BASE + axesAt);
  int G = c.G, P = c.P, N = c.N;
  Walls w;
  walls(&c, x, y, theta, c.f[F_SIZE], 1, &w);
  double v = c.wallW[i];
  double loss = v * w.sum;
  double g0 = v * w.wx, g1 = v * w.wy, g2 = v * w.wt;
  double R = c.R;
  double reach2 = 4 * R * R;
  int cell = cellIndex(&c, x, y);
  int cx = cell % G;
  int cy = (cell - cx) / G;
  int tests = 0;
  Grad gr;
  int gy0 = cy - 1 > 0 ? cy - 1 : 0, gy1 = cy + 1 < G - 1 ? cy + 1 : G - 1;
  int gx0 = cx - 1 > 0 ? cx - 1 : 0, gx1 = cx + 1 < G - 1 ? cx + 1 : G - 1;
  for (int gy = gy0; gy <= gy1; gy++)
    for (int gx = gx0; gx <= gx1; gx++)
      for (int j = c.head[gy * G + gx]; j >= 0; j = c.next[j]) {
        if (j == i) continue;
        double dx = x - c.px[j];
        double dy = y - c.py[j];
        if (dx * dx + dy * dy > reach2) continue;
        tests++;
        double d = depthGradient(&c, x, y, theta, axes, c.px[j], c.py[j], c.pt[j], c.axes + 2 * N * j, &gr);
        if (!(d > 0)) continue;
        double wt = c.pairW[i < j ? i * P + j : j * P + i];
        loss += wt * d * d;
        g0 += 2 * wt * d * gr.ax;
        g1 += 2 * wt * d * gr.ay;
        g2 += 2 * wt * d * gr.at;
      }
  c.f[F_GX] = g0;
  c.f[F_GY] = g1;
  c.f[F_GT] = g2;
  c.f[F_TESTS] = tests;
  return loss;
}

// One pair, for measuring a per-pair call boundary: Kernel.depthGradient with the derivatives
// in F_AX..F_BT.
EXPORT(sr_pair)
double sr_pair(uint32_t at, double xa, double ya, double ta, uint32_t uaAt, double xb, double yb, double tb,
               uint32_t ubAt) {
  Ctx c = load(at);
  Grad g;
  double d = depthGradient(&c, xa, ya, ta, (const double *)(BASE + uaAt), xb, yb, tb, (const double *)(BASE + ubAt), &g);
  double *f = c.f;
  f[F_AX] = g.ax;
  f[F_AY] = g.ay;
  f[F_AT] = g.at;
  f[F_BX] = g.bx;
  f[F_BY] = g.by;
  f[F_BT] = g.bt;
  return d;
}
