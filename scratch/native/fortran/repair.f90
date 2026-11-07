! Fortran port of sr_evaluate in c/repair.c (the shrink_repair objective over every pair and
! wall), for comparing a Fortran build with the C one. Arrays hold 0-based piece indices as in
! the TypeScript; the expressions keep its operation order.
module repair_f
  use iso_c_binding
  use, intrinsic :: ieee_arithmetic
  implicit none
  real(c_double), parameter :: PI = 3.141592653589793d0
contains

  pure real(c_double) function js_round(x)
    real(c_double), intent(in) :: x
    ! real ceiling without an integer conversion: aint truncates toward zero
    js_round = aint(x)
    if (x > 0d0 .and. js_round /= x) js_round = js_round + 1d0
    if (js_round - 0.5d0 > x) js_round = js_round - 1d0
  end function

  pure real(c_double) function js_hypot(a, b)
    real(c_double), intent(in) :: a, b
    real(c_double) :: x, y, mx, s, comp, n, summand, pre
    x = abs(a)
    y = abs(b)
    mx = max(x, y)
    if (mx == 0d0) then
      js_hypot = 0d0
      return
    end if
    s = 0d0
    comp = 0d0
    n = x / mx
    summand = n * n - comp
    pre = s + summand
    comp = (pre - s) - summand
    s = pre
    n = y / mx
    summand = n * n - comp
    s = s + summand
    js_hypot = sqrt(s) * mx
  end function

  pure real(c_double) function offset(rel, step)
    real(c_double), intent(in) :: rel, step
    real(c_double) :: t
    t = mod(rel, step)
    if (t < 0d0) t = t + step
    if (t > step / 2d0) then
      offset = step - t
    else
      offset = t
    end if
  end function

  real(c_double) function sr_evaluate_f(N, M, P, G, px, py, pt, axes, head, next, cellOf, pairW, wallW, &
      pairI, pairJ, pairD, wallDepth, wallCos, wallSin, wallAngle, grad, f, gradient) bind(C, name="sr_evaluate_f")
    integer(c_int), value :: N, M, P, G, gradient
    real(c_double), intent(in) :: px(0:*), py(0:*), pt(0:*), axes(0:*), pairW(0:*), wallW(0:*)
    real(c_double), intent(in) :: wallCos(0:*), wallSin(0:*), wallAngle(0:*)
    integer(c_int32_t), intent(in) :: head(0:*), next(0:*), cellOf(0:*)
    integer(c_int32_t), intent(inout) :: pairI(0:*), pairJ(0:*)
    real(c_double), intent(inout) :: pairD(0:*), wallDepth(0:*), grad(0:*), f(0:*)
    integer :: i, j, k, cnt, cell, cx, cy, gx, gy, e, pass, edge, ia, ib
    real(c_double) :: R, rr, step, reach2, ax, ay, dx, dy, d, value, raw, deepest, w, fw, sz, limit
    real(c_double) :: extra, relA, relB, ca, cb, best, s, ux, uy, qt, rel, vertex, va, vx, vy, ddx, ddy
    real(c_double) :: gax, gay, gat, gbx, gby, gbt, ta, tb, h, ox, oy, a0, wsum, wmax, wwx, wwy, wwt, ang, v
    real(c_double) :: distance, ppx, ppy, reach, wx, wy
    R = f(3)
    rr = f(4)
    step = f(5)
    if (gradient /= 0) grad(0:3 * P - 1) = 0d0
    cnt = 0
    reach2 = 4d0 * R * R
    do i = 0, P - 1
      ax = px(i)
      ay = py(i)
      cell = cellOf(i)
      cx = mod(cell, G)
      cy = (cell - cx) / G
      do gy = max(0, cy - 1), min(G - 1, cy + 1)
        do gx = max(0, cx - 1), min(G - 1, cx + 1)
          j = head(gy * G + gx)
          do while (j >= 0)
            if (j > i) then
              dx = ax - px(j)
              dy = ay - py(j)
              if (dx * dx + dy * dy <= reach2) then
                pairI(cnt) = i
                pairJ(cnt) = j
                cnt = cnt + 1
              end if
            end if
            j = next(j)
          end do
        end do
      end do
    end do
    value = 0d0
    raw = 0d0
    deepest = 0d0
    extra = PI + PI / N
    do k = 0, cnt - 1
      i = pairI(k)
      j = pairJ(k)
      dx = px(j) - px(i)
      dy = py(j) - py(i)
      gax = 0d0; gay = 0d0; gat = 0d0; gbx = 0d0; gby = 0d0; gbt = 0d0
      if (N == 0) then
        distance = js_hypot(dx, dy)
        if (gradient /= 0) then
          d = 2d0 * R - distance
          if (distance == 0d0) then
            ux = 1d0; uy = 0d0
          else
            ux = -dx / distance; uy = -dy / distance
          end if
          gax = -ux; gay = -uy; gbx = ux; gby = uy
        else
          d = 2d0 * R - distance
          if (.not. (d > 0d0)) d = 0d0
        end if
      else
        ta = pt(i)
        tb = pt(j)
        ia = 2 * N * i
        ib = 2 * N * j
        relA = ta - tb + extra
        relB = tb - ta + extra
        ca = rr + R * cos(offset(relA, step))
        best = ieee_value(1d0, ieee_negative_inf)
        pass = 0
        edge = 0
        if (gradient == 0) then
          d = -1d0
          do e = 0, N - 1
            s = dx * axes(ia + 2 * e) + dy * axes(ia + 2 * e + 1) - ca
            if (s >= 0d0) then
              d = 0d0
              exit
            end if
            if (s > best) best = s
          end do
          if (d /= 0d0) then
            cb = rr + R * cos(offset(relB, step))
            do e = 0, N - 1
              s = -(dx * axes(ib + 2 * e) + dy * axes(ib + 2 * e + 1)) - cb
              if (s >= 0d0) then
                d = 0d0
                exit
              end if
              if (s > best) best = s
            end do
            if (d /= 0d0) d = -best
          end if
        else
          cb = rr + R * cos(offset(relB, step))
          do e = 0, N - 1
            s = dx * axes(ia + 2 * e) + dy * axes(ia + 2 * e + 1) - ca
            if (s > best) then
              best = s; edge = e
            end if
          end do
          do e = 0, N - 1
            s = -(dx * axes(ib + 2 * e) + dy * axes(ib + 2 * e + 1)) - cb
            if (s > best) then
              best = s; pass = 1; edge = e
            end if
          end do
          d = -best
          if (best < 0d0) then
            if (pass == 0) then
              ux = axes(ia + 2 * edge); uy = axes(ia + 2 * edge + 1); qt = tb; rel = relA + edge * step
              ddx = dx; ddy = dy
            else
              ux = axes(ib + 2 * edge); uy = axes(ib + 2 * edge + 1); qt = ta; rel = relB + edge * step
              ddx = -dx; ddy = -dy
            end if
            vertex = js_round(rel / step)
            va = qt + PI / 2d0 + vertex * step
            vx = R * cos(va)
            vy = R * sin(va)
            if (pass == 0) then
              gax = ux; gay = uy; gat = (ddx + vx) * uy - (ddy + vy) * ux
              gbx = -ux; gby = -uy; gbt = vy * ux - vx * uy
            else
              gbx = ux; gby = uy; gbt = (ddx + vx) * uy - (ddy + vy) * ux
              gax = -ux; gay = -uy; gat = vy * ux - vx * uy
            end if
          end if
        end if
      end if
      pairD(k) = d
      if (.not. (d > 0d0)) cycle
      w = pairW(i * P + j)
      raw = raw + d * d
      value = value + w * d * d
      if (d > deepest) deepest = d
      if (gradient /= 0) then
        fw = 2d0 * w * d
        grad(3 * i) = grad(3 * i) + fw * gax
        grad(3 * i + 1) = grad(3 * i + 1) + fw * gay
        grad(3 * i + 2) = grad(3 * i + 2) + fw * gat
        grad(3 * j) = grad(3 * j) + fw * gbx
        grad(3 * j + 1) = grad(3 * j + 1) + fw * gby
        grad(3 * j + 2) = grad(3 * j + 2) + fw * gbt
      end if
    end do
    sz = f(0)
    limit = sz * f(6)
    do i = 0, P - 1
      wsum = 0d0; wmax = 0d0; wwx = 0d0; wwy = 0d0; wwt = 0d0
      a0 = pt(i) + PI / 2d0
      if (M == 0) then
        distance = js_hypot(px(i), py(i))
        if (.not. (distance + R <= limit)) then
          ppx = px(i); ppy = py(i); ox = 0d0; oy = 0d0
          if (N /= 0) then
            if (distance == 0d0) then
              ang = 0d0
            else
              ang = atan2(py(i), px(i))
            end if
            vertex = js_round((ang - a0) / step)
            ang = a0 + vertex * step
            ox = R * cos(ang); oy = R * sin(ang)
            ppx = ppx + ox; ppy = ppy + oy
          end if
          reach = js_hypot(ppx, ppy)
          if (N == 0) then
            d = reach + f(7) - limit
          else
            d = reach + 0d0 - limit
          end if
          if (d > 0d0) then
            wsum = d * d; wmax = d
            if (gradient /= 0) then
              if (reach == 0d0) then
                ux = 1d0; uy = 0d0
              else
                ux = ppx / reach; uy = ppy / reach
              end if
              wwx = 2d0 * d * ux; wwy = 2d0 * d * uy; wwt = 2d0 * d * (ox * uy - oy * ux)
            end if
          end if
        end if
      else
        do e = 0, M - 1
          wx = wallCos(e); wy = wallSin(e)
          h = px(i) * wx + py(i) * wy
          if (h + R <= limit) cycle
          ox = 0d0; oy = 0d0
          if (N == 0) then
            d = h + f(7) - limit
          else
            vertex = js_round((wallAngle(e) - a0) / step)
            ang = a0 + vertex * step
            ox = R * cos(ang); oy = R * sin(ang)
            d = h + ox * wx + oy * wy - limit
          end if
          if (.not. (d > 0d0)) cycle
          wsum = wsum + d * d
          if (d > wmax) wmax = d
          if (gradient /= 0) then
            wwx = wwx + 2d0 * d * wx; wwy = wwy + 2d0 * d * wy; wwt = wwt + 2d0 * d * (ox * wy - oy * wx)
          end if
        end do
      end if
      wallDepth(i) = wmax
      if (wsum == 0d0) cycle
      v = wallW(i)
      raw = raw + wsum
      value = value + v * wsum
      if (wmax > deepest) deepest = wmax
      if (gradient /= 0) then
        grad(3 * i) = grad(3 * i) + v * wwx
        grad(3 * i + 1) = grad(3 * i + 1) + v * wwy
        grad(3 * i + 2) = grad(3 * i + 2) + v * wwt
      end if
    end do
    f(8) = raw
    f(9) = value
    f(10) = deepest
    f(11) = cnt
    sr_evaluate_f = value
  end function
end module
