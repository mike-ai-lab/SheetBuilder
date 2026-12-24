# ================= DETAIL CALLOUT GENERATOR (IAMS) =================
module IAMS_DetailCallout
  extend self
  def c(v); v.to_f.cm; end

  def tag(m, name, dashed)
    t = m.layers[name] || m.layers.add(name)
    if dashed
      begin
        ls = m.line_styles['Dash']
        t.line_style = ls if ls && t.line_style.nil?
      rescue StandardError
      end
    end
    t
  end

  def run
    prompts = ['Text line 1', 'Text line 2 (number)', 'Boundary radius (cm)', 'Bubble radius (cm)',
               'Bubble direction (deg, 0=right, 90=up)', 'Centre-to-centre distance (cm)',
               'Bubble line', 'Plane', 'Size factor', 'Insert X (cm)', 'Insert Y (cm)', 'Insert Z (cm)']
    defs  = ['DTL', '03', '18.13', '11.27', '154.5', '49.83', 'Dashed', 'Front (XZ)', '1.0', '0', '0', '0']
    lists = ['', '', '', '', '', '', 'Dashed|Solid', 'Front (XZ)|Plan (XY)', '', '', '', '']
    r = UI.inputbox(prompts, defs, lists, 'Detail Callout')
    return unless r
    s  = r[8].to_f; s = 1.0 if s <= 0
    rb = r[2].to_f * s; rc = r[3].to_f * s
    ang = r[4].to_f.degrees
    dist = [r[5].to_f * s, rb + rc + 1].max
    plan = r[7].start_with?('Plan')

    m = Sketchup.active_model
    m.start_operation('Detail Callout', true)
    dash_tag = tag(m, 'STD-DASH Detail Callout', true)
    txt_tag  = tag(m, 'DWG-SHEET HOB Annotation', false)

    g = m.active_entities.add_group
    g.name = "DETAIL CALLOUT #{r[0]} #{r[1]}".strip
    e = g.entities
    pt  = lambda { |x, z| Geom::Point3d.new(c(x), 0, c(z)) }
    dir = [Math.cos(ang), Math.sin(ang)]                # boundary -> bubble
    cb  = [0.0, 0.0]
    cc  = [dir[0] * dist / s, dir[1] * dist / s].map { |v| v * s }

    # boundary circle (starts at leader point)
    xb = Geom::Vector3d.new(dir[0], 0, dir[1])
    eb = e.add_arc(pt.call(*cb), xb, Y_AXIS.reverse, c(rb), 0, 2 * Math::PI, 34)
    eb.each { |ed| ed.layer = dash_tag }

    # bubble circle (starts at leader point, facing boundary)
    xc = Geom::Vector3d.new(-dir[0], 0, -dir[1])
    ec = e.add_arc(pt.call(*cc), xc, Y_AXIS.reverse, c(rc), 0, 2 * Math::PI, 102)
    ec.each { |ed| ed.layer = dash_tag } if r[6] == 'Dashed'

    # leader: bubble edge -> boundary edge (solid, Layer0)
    p1 = pt.call(cc[0] - dir[0] * rc, cc[1] - dir[1] * rc)
    p2 = pt.call(cb[0] + dir[0] * rb, cb[1] + dir[1] * rb)
    e.add_line(p1, p2)

    # texts (screen text, same offsets as sample, scaled)
    [[r[0], -6.61, 3.20], [r[1], -4.91, -2.40]].each do |str, ox, oz|
      next if str.to_s.strip.empty?
      t = e.add_text(str.to_s, pt.call(cc[0] + ox * s, cc[1] + oz * s))
      begin; t.leader_type = 2; t.arrow_type = 2; rescue StandardError; end
      t.layer = txt_tag
    end

    g.transform!(Geom::Transformation.rotation(ORIGIN, X_AXIS, -90.degrees)) if plan
    g.transform!(Geom::Transformation.translation(Geom::Vector3d.new(c(r[9]), c(r[10]), c(r[11]))))
    m.commit_operation
    m.selection.clear; m.selection.add(g)
    puts "Created #{g.name}"
  rescue StandardError => ex
    m.abort_operation if m
    puts "Detail Callout error: #{ex.message}"
  end
end
IAMS_DetailCallout.run