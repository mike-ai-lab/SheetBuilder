# ============ MATERIAL TAG / LEVEL MARKER / BREAK LINE (IAMS) ============
module IAMS_Annot
  extend self
  ANN  = 'DWG-SHEET TEST Annotation'
  DASH = 'DWG-SHEET TEST Dashed'
  def c(v); v.to_f.cm; end
  def pt(x, z); Geom::Point3d.new(c(x), 0, c(z)); end
  def blk(m)
    m.materials['AnnBlack'] || m.materials.add('AnnBlack').tap { |x| x.color = Sketchup::Color.new(0, 0, 0) }
  end
  def layer(m, name, dashed = false)
    l = m.layers[name] || m.layers.add(name)
    if dashed
      begin
        ls = m.line_styles['Dash']; l.line_style = ls if ls && l.line_style.nil?
      rescue StandardError
      end
    end
    l
  end
  def front(face, mat)            # face must look at viewer (-Y)
    face.reverse! if face.normal.y > 0
    face.material = mat; face.back_material = mat
  end
  def place(g, plan, x, y, z)
    g.transform!(Geom::Transformation.rotation(ORIGIN, X_AXIS, -90.degrees)) if plan
    g.transform!(Geom::Transformation.translation(Geom::Vector3d.new(c(x), c(y), c(z))))
  end
  def common_prompts; ['Plane', 'Size factor', 'Insert X (cm)', 'Insert Y (cm)', 'Insert Z (cm)']; end
  def common_defs;    ['Front (XZ)', '1.0', '0', '0', '0']; end
  def common_lists;   ['Front (XZ)|Plan (XY)', '', '', '', '']; end

  def run
    r = UI.inputbox(['Create'], ['Material Tag'], ['Material Tag|Level Marker|Break Line'], 'Annotation')
    return unless r
    { 'Material Tag' => :tag, 'Level Marker' => :level, 'Break Line' => :brk }[r[0]].then { |s| send(s) }
  end

  # ---------------- MATERIAL / ITEM TAG ----------------
  def tag
    r = UI.inputbox(['Tag text', 'Leader length (cm)', 'Leader side'] + common_prompts,
                    ['WD02', '20.17', 'Dot left'] + common_defs,
                    ['', '', 'Dot left|Dot right'] + common_lists, 'Material Tag')
    return unless r
    s = r[4].to_f; s = 1.0 if s <= 0
    sd = r[2] == 'Dot left' ? 1 : -1
    m = Sketchup.active_model; m.start_operation('Material Tag', true)
    mat = blk(m)
    g = m.active_entities.add_group; g.name = "MATERIAL TAG #{r[0]}"; g.layer = layer(m, ANN)
    e = g.entities
    lead = r[1].to_f * s; bh = 12.4 * s; th = 4.55 * s; ext = 0.05 * s

    # text first (to size the box)
    tg = e.add_group; tg.name = "TAG TEXT #{r[0]}"
    tg.entities.add_3d_text(r[0].to_s, TextAlignLeft, 'Arial', true, false, c(th), 0.0, 0.0, true, c(ext))
    tg.entities.grep(Sketchup::Face).each do |f|
      if f.normal.z.abs > 0.99
        want = f.bounds.center.z > c(ext) / 2.0 ? 1 : -1
        f.reverse! if (f.normal.z > 0 ? 1 : -1) != want
      end
      f.material = mat; f.back_material = mat
    end
    tg.transform!(Geom::Transformation.rotation(ORIGIN, X_AXIS, 90.degrees))
    tw = tg.bounds.width.to_cm
    bw = [30.0 * s, tw + 6 * s].max
    bx0 = sd > 0 ? lead : -lead - bw
    bx1 = bx0 + bw
    ctr = tg.bounds.center
    tg.transform!(Geom::Transformation.translation(
      Geom::Vector3d.new(c((bx0 + bx1) / 2.0) - ctr.x, 0, -ctr.z)))

    # box
    bg = e.add_group; bg.name = "TAG BOX #{r[0]}"
    b = bg.entities
    b.add_line(pt(bx0, -bh / 2), pt(bx1, -bh / 2)); b.add_line(pt(bx1, -bh / 2), pt(bx1, bh / 2))
    b.add_line(pt(bx1, bh / 2), pt(bx0, bh / 2));   b.add_line(pt(bx0, bh / 2), pt(bx0, -bh / 2))
    # leader
    e.add_line(pt(0, 0), pt(sd > 0 ? bx0 : bx1, 0))
    # dot
    dg = e.add_group; dg.name = 'TAG DOT'
    ed = dg.entities.add_circle(pt(0, 0), Y_AXIS, c(1.4 * s), 16)
    front(dg.entities.add_face(ed), mat)

    place(g, r[3].start_with?('Plan'), r[5], r[6], r[7])
    m.commit_operation; m.selection.clear; m.selection.add(g)
  rescue StandardError => ex
    m.abort_operation if m; puts "Tag error: #{ex.message}"
  end

  # ---------------- LEVEL MARKER ----------------
  def level
    r = UI.inputbox(['Label', 'Dashed line length (cm)', 'Line side'] + common_prompts,
                    ['FFL ±0', '29.2', 'Left'] + common_defs,
                    ['', '', 'Left|Right'] + common_lists, 'Level Marker')
    return unless r
    s = r[4].to_f; s = 1.0 if s <= 0
    sd = r[2] == 'Left' ? -1 : 1
    m = Sketchup.active_model; m.start_operation('Level Marker', true)
    mat = blk(m)
    g = m.active_entities.add_group; g.name = "LEVEL #{r[0]}"; g.layer = layer(m, ANN)
    e = g.entities
    sym = e.add_group; sym.name = 'LEVEL SYMBOL'
    ln = sym.entities.add_line(pt(0, 0), pt(sd * r[1].to_f * s, 0))
    ln.layer = layer(m, DASH, true) if ln
    tri = sym.entities.add_group; tri.name = 'LEVEL TRIANGLE'
    front(tri.entities.add_face(pt(-3 * s, 2.6 * s), pt(3 * s, 2.6 * s), pt(0, 0)), mat)
    tx = sd < 0 ? 4.04 * s : -4.04 * s - 12 * s
    e.add_text(r[0].to_s, pt(tx, 2.6 * s))
    place(g, r[3].start_with?('Plan'), r[5], r[6], r[7])
    m.commit_operation; m.selection.clear; m.selection.add(g)
  rescue StandardError => ex
    m.abort_operation if m; puts "Level error: #{ex.message}"
  end

  # ---------------- BREAK LINE ----------------
  def brk
    r = UI.inputbox(['Total length (cm)', 'Direction', 'Zigzags'] + common_prompts,
                    ['110.63', 'Vertical', 'Both ends'] + common_defs,
                    ['', 'Vertical|Horizontal', 'Both ends|Start only|End only'] + common_lists, 'Break Line')
    return unless r
    s = r[4].to_f; s = 1.0 if s <= 0
    m = Sketchup.active_model; m.start_operation('Break Line', true)
    g = m.active_entities.add_group; g.name = 'BREAK LINE'; g.layer = layer(m, ANN)
    e = g.entities
    l = [r[0].to_f, 30.0 / s].max * s
    zig = lambda { |z0| # zigzag starting at z0 going up; returns top z
      a = pt(0, z0); b = pt(4.39 * s, z0 + 3.93 * s); cc = pt(-5.3 * s, z0 + 3.93 * s); d = pt(0, z0 + 8.12 * s)
      e.add_line(a, b); e.add_line(b, cc); e.add_line(cc, d); z0 + 8.12 * s
    }
    lo = r[2] != 'End only'; hi = r[2] != 'Start only'
    z = 0.0
    if lo
      e.add_line(pt(0, 0), pt(0, 7.19 * s)); z = zig.call(7.19 * s)
    end
    top_start = hi ? l - 5.55 * s - 8.12 * s : l
    e.add_line(pt(0, z), pt(0, top_start))
    if hi
      zt = zig.call(top_start); e.add_line(pt(0, zt), pt(0, l))
    end
    g.transform!(Geom::Transformation.rotation(ORIGIN, Y_AXIS, 90.degrees)) if r[1] == 'Horizontal'
    place(g, r[3].start_with?('Plan'), r[5], r[6], r[7])
    m.commit_operation; m.selection.clear; m.selection.add(g)
  rescue StandardError => ex
    m.abort_operation if m; puts "Break line error: #{ex.message}"
  end
end
IAMS_Annot.run