# ---- shoes: procedural lofted shoes (clean shapes instead of foot shells)
def shoe_gen(name, heel_h, toe_h, wscale=1.0, toe_point=0.0, collar=0.0, heel_block=0.0, sole=0.012, rows=14, segs=12):
    v, f, w = [], [], []
    for side in (1, -1):
        x0, x1, y0, y1 = foot_bounds(side)
        fb = "foot_l" if side > 0 else "foot_r"
        bb = "ball_l" if side > 0 else "ball_r"
        cb = "calf_l" if side > 0 else "calf_r"
        hw = (x1 - x0) / 2 * wscale + 0.008
        L = (y1 - y0) + 0.022
        yh = y1 + 0.012
        xc_h = (x0 + x1) / 2 + side * 0.004
        xc_t = (x0 + x1) / 2 - side * 0.006
        base = len(v)
        for r in range(rows + 1):
            t = r / rows                                   # 0 heel .. 1 toe
            y = yh - L * t
            xc = xc_h + (xc_t - xc_h) * t
            wd = hw * (0.72 + 0.28 * math.sin(min(1.0, t / 0.72) * math.pi / 2))
            if t > 0.8:
                wd *= math.sqrt(max(0.02, 1 - ((t - 0.8) / 0.2) ** 2)) * (1 - toe_point) + wd * toe_point * 0.0
            hh = heel_h + (toe_h - heel_h) * sm(0.15, 0.75, t) + collar * (1 - sm(0.0, 0.35, t))
            if t > 0.85:
                hh *= max(0.35, math.sqrt(max(0.0, 1 - ((t - 0.85) / 0.15) ** 2)))
            for k in range(segs):
                a = math.pi * k / (segs - 1)               # 0 .. pi : left side over the top to the right side
                ex = math.cos(a)
                ez = math.sin(a)
                px = xc + ex * wd * (1.0 if abs(ex) > 0.2 else 1.0)
                pz = minz + sole * 0.3 + (abs(ez) ** 0.8) * hh
                v.append(Vector((px, y, pz)))
                ww = {fb: 1.0} if t < 0.55 else ({bb: 1.0} if t > 0.75 else {fb: 1 - sm(0.55, 0.75, t), bb: sm(0.55, 0.75, t)})
                if collar > 0 and t < 0.3 and pz > minz + heel_h:
                    ww = {fb: 0.5, cb: 0.5}
                w.append(ww)
            # sole bottom points
        for r in range(rows):
            for k in range(segs - 1):
                a0 = base + r * segs + k
                q = (a0, a0 + 1, a0 + segs + 1, a0 + segs)
                f.append(q if side > 0 else q[::-1])
        # flat sole underneath: connect first and last column of each row
        for r in range(rows):
            a0 = base + r * segs
            q = (a0, a0 + segs, a0 + 2 * segs - 1, a0 + segs - 1)
            f.append(q if side < 0 else q[::-1])
        # heel cap / toe cap fans
        hc = len(v); v.append(Vector((xc_h, yh + 0.004, minz + heel_h * 0.5))); w.append({fb: 1.0})
        for k in range(segs - 1):
            f.append((base + k + 1, base + k, hc) if side > 0 else (base + k, base + k + 1, hc))
        f.append((base, base + segs - 1, hc) if side > 0 else (base + segs - 1, base, hc))
        if heel_block > 0:
            hb = box_mesh("heelb", Vector((xc_h, y1 - 0.02, minz + 0.02)), (0.017, 0.02, 0.02), const_w(fb), "cloth_shoes")
            heel_objs.append(hb)
    ob = build_mesh(name, v, f, w, "cloth_shoes")
    for hb in heel_objs:
        merge_into(ob, hb)
    heel_objs.clear()
    return ob
heel_objs = []
pieces["shoes_sneakers"] = shoe_gen("shoes_sneakers", 0.085, 0.05, wscale=1.12, sole=0.03)
pieces["shoes_formal"] = shoe_gen("shoes_formal", 0.07, 0.04, wscale=1.0)
pieces["shoes_hightops"] = shoe_gen("shoes_hightops", 0.085, 0.05, wscale=1.12, collar=0.07)
pieces["shoes_boots"] = shoe_gen("shoes_boots", 0.09, 0.055, wscale=1.1, collar=0.13)
pieces["shoes_heels"] = shoe_gen("shoes_heels", 0.06, 0.035, wscale=0.95, heel_block=1.0)
