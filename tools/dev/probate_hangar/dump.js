// The Probate hangar mock's own code, run once to bake what the game loads (bake.py appends this to the
// page's script). Everything here calls the mock's functions: nothing is redrawn or re-derived.
window.__dump = function (cfgSrc) {
  const cfg = Function('return ' + cfgSrc)();
  const out = {png: {}, f32: {}, meta: {}};
  const png = (name, c) => { out.png[name] = c.toDataURL('image/png').split(',')[1]; };
  const f32 = (name, arr) => {
    const u8 = new Uint8Array(arr.buffer.slice(0));
    let s = '';
    for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000));
    out.f32[name] = btoa(s);
  };
  const canvasOf = (im) => { const c = document.createElement('canvas'); c.width = im.width; c.height = im.height; c.getContext('2d').drawImage(im, 0, 0); return c; };

  // ---- the light: the renderer with its buffers in reach, the scene run at a frame with no cut
  const src = makeRenderer.toString().replace('return {ctx,a,api,compose};', 'return {ctx,a,api,compose,B:{Lr,Lg,Lb,Hr,Hg,Hb}};');
  if (src.indexOf('B:{Lr') < 0) throw new Error('makeRenderer changed: cannot reach its light buffers');
  const mk = eval('(' + src + ')');
  const fn = sceneP(Object.assign({}, cfg, {crew: 0})); // the crew's hand lamp moves: it is lit live, not baked
  const lightAt = (t) => { const cv = document.createElement('canvas'); cv.width = W; cv.height = H; const R = mk(cv, fn); fn(R, t); return R; };
  const steady = lightAt(2.0);           // frame 60: the line moving, no torch, every wall lamp at 1
  const dipped = lightAt(0);             // frame 0: the tired lamp at 0.45, nothing cut yet
  for (const k of ['Lr', 'Lg', 'Lb', 'Hr', 'Hg', 'Hb']) { f32(k, steady.B[k]); f32('dip_' + k, dipped.B[k]); }
  png('mock_t2', steady.ctx.canvas);

  // ---- the hall, the belt, the line's props and the lift as the mock loaded them
  // the hall as the mock lights it: grimed when its settings say so, without the grime's banner shadows
  // (the game's banners cast their own)
  if (cfg.grime && typeof grimeBase === 'function') {
    const ban = BAN.slice(); BAN.length = 0; GBASE = null;
    const gb = grimeBase(TIMG[cfg.bg]);
    BAN.push(...ban); GBASE = null;
    if (!gb) throw new Error('grimeBase gave nothing: the hall or the lamp glass had not loaded');
    png('albedo', gb.c);
  } else png('albedo', canvasOf(TIMG[cfg.bg]));
  const BT = BELTS[cfg.belt];
  png('belt', canvasOf(BIMG[cfg.belt]));
  png('belt_surface', beltSurface(BT, BIMG[cfg.belt]));
  out.meta.belt = {x0: BT.x0, y0: BT.y0, top: BT.top, s0: BT.s0, s1: BT.s1, foot: BT.foot, bext: BEXT, slat: SLAT, fps: FPS};
  for (const [k, id] of [['rail', cfg.rail], ['trolley', cfg.trol], ['hook', cfg.hook], ['lift', cfg.lift]]) {
    const L = PR(k, id); png(k, canvasOf(L.im));
    const m = {}; for (const q in L.p) if (q !== 'src') m[q] = L.p[q]; out.meta[k] = m;
  }
  // the floor scrap: its own layer, so a new floor pick swaps one file
  const sc = document.createElement('canvas'); sc.width = W; sc.height = H; const sg = sc.getContext('2d');
  for (const [k, sx, sy] of SCRAP) { const q = PIMGS[k]; sg.fillStyle = 'rgba(0,0,0,.35)'; sg.fillRect(sx + 1, sy - 1, q.width - 2, 2); sg.drawImage(q, sx, sy - q.height); }
  png('scrap', sc);
  // the belt frame's oil and caked grime, laid over the belt and its parts (grime.js beltGrime)
  if (typeof beltGrime === 'function') {
    const bg = document.createElement('canvas'); bg.width = W; bg.height = H;
    beltGrime(bg.getContext('2d'), BT.top);
    png('belt_grime', bg);
  }
  out.meta.puddles = typeof PUDDLES !== 'undefined' ? PUDDLES : [];
  png('cube', canvasOf(PIMGS['cube627']));
  out.meta.scrap = SCRAP;
  // the wall lamps' glass, as the mock lays it (13 x 14 round each lamp)
  const ge = document.createElement('canvas'); ge.width = W; ge.height = H; const gg = ge.getContext('2d');
  WALL_LAMPS.forEach(([lx, ly]) => gg.drawImage(WEM, lx - 6, ly - 7, 13, 14, lx - 6, ly - 7, 13, 14));
  png('glass', ge);
  out.meta.wall_lamps = WALL_LAMPS;
  out.meta.ceil = CEIL;
  out.meta.ydrones = YDRONES;
  out.meta.ph = {};
  for (const k in PH) { const h = PH[k], m = {}; for (const q in h) if (q !== 'src') m[q] = h[q]; out.meta.ph[k] = m; }

  // ---- the hung wrecks, their stages, their parts at every angle and each part's fall
  const list = hung(cfg.w, 1), HF = 158, BY = BT.top, BXS = BT.x0 - BEXT + 2;
  out.meta.line = {step: STEP, stx: STX, hf: HF, rail_top: RAIL_TOP, period: P_, ang: ANG, cool_s: COOL_S, hooks: []};
  list.forEach((b, i) => {
    const sd = stripData(i, b), hk = {cw: b.c.width, ch: b.c.height, w: b.w, h: b.h, pad: b.pad, stages: [], parts: []};
    sd.stages.forEach((s, k) => {
      png('line/h' + i + '_s' + k, s.c);
      if (s.heat) png('line/h' + i + '_s' + k + '_heat', s.heat);
      const hw = Math.max(4, Math.round(s.w * 0.28)), cx = Math.round(s.w / 2);
      hk.stages.push({x0: s.x0, y0: s.y0, w: s.w, h: s.h, count: s.count, cx, hw, heat: !!s.heat, lug_l: lugRow(s, cx - hw), lug_r: lugRow(s, cx + hw)});
    });
    const bx0 = Math.round(STX - b.c.width / 2), by0 = Math.round(HF - b.c.height + b.pad);
    sd.pieces.forEach((p, j) => {
      const R_ = spins(p), D = R_[0].D, at = document.createElement('canvas');
      at.width = D * ANG; at.height = D; const ag = at.getContext('2d');
      R_.forEach((r, a) => ag.drawImage(r.c, a * D, 0));
      png('line/h' + i + '_p' + j, at);
      if (R_[0].hc) {
        const ht = document.createElement('canvas'); ht.width = D * ANG; ht.height = D; const hg = ht.getContext('2d');
        R_.forEach((r, a) => hg.drawImage(r.hc, a * D, 0));
        png('line/h' + i + '_p' + j + '_heat', ht);
      }
      const sim = fallSim(i + ':' + j + ':' + BY, p, bx0 + p.x0 + p.w / 2, by0 + p.y0 + p.h / 2, BY, BXS, FPS);
      hk.parts.push({x0: p.x0, y0: p.y0, w: p.w, h: p.h, n: p.n, cut: p.cut, D, heat: !!R_[0].hc, rest: sim.rest,
        below: R_.map(r => r.below), wid: R_.map(r => r.wid), ht: R_.map(r => r.ht),
        sim: {frames: sim.frames.map(f => [f.x, f.y, f.ai]), impact: sim.impact, heft: sim.heft, lock: [sim.lock.x, sim.lock.y, sim.lock.ai]}});
    });
    out.meta.line.hooks.push(hk);
  });
  return JSON.stringify(out);
};

// The mock's whole frame at room-clock second t (crew and all), to lay beside the game's still.
window.__frame = function (cfgSrc, t) {
  const cfg = Function('return ' + cfgSrc)();
  const cv = document.createElement('canvas'); cv.width = W; cv.height = H;
  const fn = sceneP(cfg), R = makeRenderer(cv, fn);
  fn(R, t);
  return cv.toDataURL('image/png').split(',')[1];
};
