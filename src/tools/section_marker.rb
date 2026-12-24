# encoding: UTF-8
# MSHK STD SHEET — Section Marker tool

module MSHK
  module Tools
    module SectionMarker
      extend self

      DEFAULTS = {
        'letter'  => 'A', 'length'  => '346.9', 'arrow'  => 'Left',
        'linedir' => 'Down', 'size'  => '1.0',  'dashed' => 'No',
        'plane'   => 'Front (XZ)', 'font'  => Helpers::DEFAULT_FONT
      }.freeze

      # Build a preview group, arm the placement cursor
      def arm(params)
        p = DEFAULTS.merge(params)
        Debug.info "SectionMarker.arm letter=#{p['letter']}"
        builder = ->(entities) { build(entities, p) }
        PlacementTool.activate(builder)
      rescue StandardError => ex
        Debug.exception(ex, 'SectionMarker.arm')
      end

      # Remove place_instance — PlacementTool now stamps directly via builder_proc

      def build(entities, p)
        s      = [p['size'].to_f, 0.01].max
        font   = p['font'].to_s.empty? ? Helpers::DEFAULT_FONT : p['font']
        letter = p['letter'].to_s.strip.upcase; letter = 'A' if letter.empty?
        dx     = p['arrow'] == 'Left' ? -1 : 1
        dz     = p['linedir'] == 'Down' ? -1 : 1
        plan   = p['plane'].to_s.start_with?('Plan')
        dashed = p['dashed'] == 'Yes'

        rad  = 8.6*s; hh = 11.7*s; tip = 14.19*s
        lh   = 8.51*s; dep = 0.75*s; tw2 = 8.0*s; th = 2.3*s
        len  = [p['length'].to_f, 2*hh+th+2*s].max
        blk  = Helpers.black_mat(Sketchup.active_model)

        pt = ->(x,z) { Helpers.pt(x, z) }

        grp       = entities.add_group
        grp.name  = "SECTION MARKER #{letter}-#{letter}"

        # Head
        head   = grp.entities.add_group; head.name = 'HEAD'
        wedge  = head.entities.add_group; wedge.name = 'ARROW'
        pts    = [pt[0,hh], pt[dx*tip,0], pt[0,-hh]]
        13.times { |i| a=(-90+15*i).degrees; pts << pt[dx*rad*Math.cos(a), rad*Math.sin(a)] }
        Helpers.paint_front(wedge.entities.add_face(pts), Sketchup.active_model)
        head.entities.add_circle(pt[0,0], Y_AXIS, Helpers.c(rad), 24)

        lg = head.entities.add_group; lg.name = "LETTER #{letter}"
        lg.entities.add_3d_text(letter, TextAlignCenter, font, true, false,
                                Helpers.c(lh), 0.0, 0.0, true, Helpers.c(dep))
        lg.entities.grep(Sketchup::Face).each do |f|
          if f.normal.z.abs > 0.99
            want = f.bounds.center.z > Helpers.c(dep)/2.0 ? 1 : -1
            f.reverse! if (f.normal.z > 0 ? 1 : -1) != want
          end
          f.material = blk; f.back_material = blk
        end
        lg.transform!(Geom::Transformation.rotation(ORIGIN, X_AXIS, 90.degrees))
        ctr = lg.bounds.center
        lg.transform!(Geom::Transformation.translation(Geom::Vector3d.new(-ctr.x, 0, -ctr.z)))

        # Line + tail tick
        ln   = grp.entities.add_group; ln.name = 'SECTION LINE'
        far  = dz*(len-hh); near = far - dz*th
        edge = ln.entities.add_line(pt[0, dz*hh], pt[0, near])
        tick = ln.entities.add_face(pt[0,near], pt[dx*tw2,near], pt[dx*tw2,far], pt[0,far])
        Helpers.paint_front(tick, Sketchup.active_model)
        if dashed && edge
          tag = Helpers.named_layer(Sketchup.active_model, 'MSHK-SECTION-DASHED', dashed: true)
          edge.layer = tag rescue nil
        end

        Helpers.place(grp, plan: plan, x: 0, y: 0, z: 0)
        grp
      end
    end
  end
end
