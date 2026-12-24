# ===================== MAKE ISO VIEW OF SELECTION (IAMS) =====================
module IAMS_Iso
  extend self
  def run
    m = Sketchup.active_model
    sel = m.selection.to_a.select { |e| e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance) }
    if sel.empty?
      Sketchup.status_text = 'ISO: select one or more groups/components first'
      puts 'ISO: nothing selected'; return
    end
    r = UI.inputbox(['Mode', 'Horizontal rotation (deg)', 'Turn', 'Vertical tilt (deg)',
                     'Gap beside original (cm)', 'Set Front + Parallel camera'],
                    ['Copy beside original', '45', 'Left (like sample)', '45', '30', 'Yes'],
                    ['Copy beside original|Rotate in place', '', 'Left (like sample)|Right', '',
                     '', 'Yes|No'], 'Make ISO')
    return unless r
    h   = r[1].to_f.degrees * (r[2].start_with?('Right') ? -1 : 1)
    v   = r[3].to_f.degrees
    copy = r[0].start_with?('Copy')

    m.start_operation('Make ISO', true)
    # bounds of the whole selection
    bb = Geom::BoundingBox.new; sel.each { |e| bb.add(e.bounds) }
    piv = bb.center
    rot = Geom::Transformation.rotation(piv, X_AXIS, v) * Geom::Transformation.rotation(piv, Z_AXIS, h)

    targets = if copy
                sel.map do |e|
                  n = m.active_entities.add_instance(e.definition, e.transformation)
                  n.name = "#{e.name.to_s.empty? ? e.definition.name : e.name} - ISO"
                  n.material = e.material; n.layer = e.layer
                  n.make_unique if n.is_a?(Sketchup::Group)
                  n
                end
              else
                sel
              end
    targets.each { |e| e.transform!(rot) }

    # re-seat: on ground (min z = original min z) and beside original when copying
    nb = Geom::BoundingBox.new; targets.each { |e| nb.add(e.bounds) }
    dx = copy ? (bb.max.x + r[4].to_f.cm) - nb.min.x : 0
    dy = bb.center.y - nb.center.y
    dz = bb.min.z - nb.min.z
    mv = Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, dz))
    targets.each { |e| e.transform!(mv) }
    m.commit_operation

    m.selection.clear; targets.each { |e| m.selection.add(e) }
    if r[5] == 'Yes'
      fb = Geom::BoundingBox.new; targets.each { |e| fb.add(e.bounds) }
      c = fb.center
      cam = Sketchup::Camera.new(Geom::Point3d.new(c.x, c.y - fb.diagonal * 3, c.z), c, Z_AXIS)
      cam.perspective = false
      m.active_view.camera = cam
      m.active_view.zoom(m.selection)
    end
    puts "ISO done: #{targets.size} object(s)"
  rescue StandardError => ex
    m.abort_operation rescue nil
    puts "ISO error: #{ex.message}"
  end
end
IAMS_Iso.run