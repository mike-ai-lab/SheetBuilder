# encoding: UTF-8
# MSHK STD SHEET — Make ISO View tool
# Operates on current selection; no click-to-place (result lands beside original).

module MSHK
  module Tools
    module IsoView
      extend self

      DEFAULTS = {
        'mode'    => 'Copy beside original', 'h_angle' => '45',
        'turn'    => 'Left',                 'v_angle' => '45',
        'gap'     => '30',                   'set_cam' => 'Yes'
      }.freeze

      def run(params)
        p   = DEFAULTS.merge(params)
        m   = Sketchup.active_model
        sel = m.selection.to_a.select { |e|
          e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
        }
        if sel.empty?
          Debug.warn 'IsoView: nothing selected'
          MSHK::UI.send_to_js('error', message: 'Select one or more groups/components first.')
          return
        end
        Debug.info "IsoView.run mode=#{p['mode']} sel=#{sel.size}"

        h     = p['h_angle'].to_f.degrees * (p['turn'].start_with?('Right') ? -1 : 1)
        v     = p['v_angle'].to_f.degrees
        copy  = p['mode'].start_with?('Copy')

        m.start_operation('MSHK Make ISO', true)
        bb  = Geom::BoundingBox.new; sel.each { |e| bb.add(e.bounds) }
        piv = bb.center
        rot = Geom::Transformation.rotation(piv, X_AXIS, v) *
              Geom::Transformation.rotation(piv, Z_AXIS, h)

        targets = if copy
                    sel.map do |ent|
                      n = m.active_entities.add_instance(ent.definition, ent.transformation)
                      n.name     = "#{ent.name.to_s.empty? ? ent.definition.name : ent.name} - ISO"
                      n.material = ent.material
                      n.layer    = ent.layer
                      n
                    end
                  else
                    sel
                  end
        targets.each { |ent| ent.transform!(rot) }

        nb = Geom::BoundingBox.new; targets.each { |ent| nb.add(ent.bounds) }
        dx = copy ? (bb.max.x + p['gap'].to_f.cm) - nb.min.x : 0
        dy = bb.center.y - nb.center.y
        dz = bb.min.z - nb.min.z
        mv = Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, dz))
        targets.each { |ent| ent.transform!(mv) }
        m.commit_operation

        m.selection.clear; targets.each { |ent| m.selection.add(ent) }

        if p['set_cam'] == 'Yes'
          fb = Geom::BoundingBox.new; targets.each { |ent| fb.add(ent.bounds) }
          c2 = fb.center
          cam = Sketchup::Camera.new(
            Geom::Point3d.new(c2.x, c2.y - fb.diagonal * 3, c2.z), c2, Z_AXIS
          )
          cam.perspective = false
          m.active_view.camera = cam
          m.active_view.zoom(m.selection)
        end
        Debug.info "IsoView done: #{targets.size} object(s)"
      rescue StandardError => ex
        begin; Sketchup.active_model.abort_operation; rescue StandardError; end
        Debug.exception(ex, 'IsoView.run')
      end
    end
  end
end
