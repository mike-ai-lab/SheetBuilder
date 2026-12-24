# ================= SECTION MARKER GENERATOR (IAMS) =================
module IAMS_SectionMarker
  extend self
  def c(v); v.to_f.cm; end
  def black_mat(m)
    m.materials['[0137_Black]'] || m.materials['SM_Black'] ||
      m.materials.add('SM_Black').tap { |x| x.color = Sketchup::Color.new(0, 0, 0) }
  end
  # front faces must face the viewer (-Y in the build plane)
  def paint_front(face, blk)
    face.reverse! if face.normal.y > 0
    face.material = blk; face.back_material = blk
  end

  def run
    prompts = ['Letter', 'Total length (cm)', 'Arrow points', 'Line runs from head',
               'Plane', 'Size factor', 'Dashed line tag', 'Insert X (cm)', 'Insert Y (cm)', 'Insert Z (cm)']
    defs  = ['A', '346.9', 'Left', 'Down', 'Front (XZ)', '1.0', 'No', '0', '0', '0']
    lists = ['', '', 'Left|Right', 'Down|Up', 'Front (XZ)|Plan (XY)', '', 'No|Yes', '', '', '']
    r = UI.inputbox(prompts, defs, lists, 'Section Marker')
    return unless r
    letter = r[0].to_s.strip.upcase; letter = 'A' if letter.empty?
    s  = r[5].to_f; s = 1.0 if s <= 0
    dx = r[2] == 'Left' ? -1 : 1          # arrow tip / tick side
    dz = r[3] == 'Down' ? -1 : 1          # line direction
    plan = r[4].start_with?('Plan'); dashed = r[6] == 'Yes'
    rad = 8.6 * s; hh = 11.7 * s; tip = 14.19 * s; lh = 8.51 * s; dep = 0.75 * s; tw = 8.0 * s; th = 2.3 * s
    len = [r[1].to_f, 2 * hh + th + 2 * s].max

    m = Sketchup.active_model
    m.start_operation('Section Marker', true)
    blk = black_mat(m)
    pt = lambda { |x, z| Geom::Point3d.new(c(x), 0, c(z)) }

    grp = m.active_entities.add_group
    grp.name = "SECTION MARKER #{letter}-#{letter}"

    # ---------- HEAD ----------
    head = grp.entities.add_group; head.name = 'HEAD'
    wedge = head.entities.add_group; wedge.name = 'ARROW'
    pts = [pt.call(0, hh), pt.call(dx * tip, 0), pt.call(0, -hh)]
    13.times do |i|
      a = (-90 + 15 * i).degrees
      pts << pt.call(dx * rad * Math.cos(a), rad * Math.sin(a))
    end
    paint_front(wedge.entities.add_face(pts), blk)
    head.entities.add_circle(pt.call(0, 0), Y_AXIS, c(rad), 24)

    lg = head.entities.add_group; lg.name = "LETTER #{letter}"
    lg.entities.add_3d_text(letter, TextAlignCenter, 'Arial', true, false, c(lh), 0.0, 0.0, true, c(dep))
    lg.entities.grep(Sketchup::Face).each do |f|
      if f.normal.z.abs > 0.99   # local: front cap at z=dep must point +Z (-> -Y after rotation)
        want = f.bounds.center.z > c(dep) / 2.0 ? 1 : -1
        f.reverse! if (f.normal.z > 0 ? 1 : -1) != want
      end
      f.material = blk; f.back_material = blk
    end
    lg.transform!(Geom::Transformation.rotation(ORIGIN, X_AXIS, 90.degrees))
    ctr = lg.bounds.center
    lg.transform!(Geom::Transformation.translation(Geom::Vector3d.new(-ctr.x, 0, -ctr.z)))

    # ---------- LINE + TAIL TICK (stretchable) ----------
    ln = grp.entities.add_group; ln.name = 'SECTION LINE (move tick to stretch)'
    far  = dz * (len - hh)
    near = far - dz * th
    edge = ln.entities.add_line(pt.call(0, dz * hh), pt.call(0, near))
    tick = ln.entities.add_face(pt.call(0, near), pt.call(dx * tw, near), pt.call(dx * tw, far), pt.call(0, far))
    paint_front(tick, blk)
    if dashed && edge
      begin
        tag = m.layers['SECTION LINE - DASHED'] || m.layers.add('SECTION LINE - DASHED')
        ls = m.line_styles['Dash'] rescue nil
        tag.line_style = ls if ls
        edge.layer = tag
      rescue StandardError => ex
        puts "Dashed tag skipped: #{ex.message}"
      end
    end

    # ---------- ORIENT + PLACE ----------
    grp.transform!(Geom::Transformation.rotation(ORIGIN, X_AXIS, -90.degrees)) if plan
    grp.transform!(Geom::Transformation.translation(Geom::Vector3d.new(c(r[7]), c(r[8]), c(r[9]))))
    m.commit_operation
    m.selection.clear; m.selection.add(grp)
    puts "Created #{grp.name}  length=#{len.round(1)} cm"
  rescue StandardError => e
    m.abort_operation if m
    puts "Section Marker error: #{e.message}"
  end
end
IAMS_SectionMarker.run