# encoding: UTF-8
# MSHK STD SHEET — Material Tag tool

module MSHK
  module Tools
    module MaterialTag
      extend self

      DEFAULTS = {
        'text'   => 'WD02', 'leader' => '20.17', 'side'  => 'Dot left',
        'size'   => '1.0',  'plane'  => 'Front (XZ)',
        'font'   => Helpers::DEFAULT_FONT
      }.freeze

      def arm(params)
        p = DEFAULTS.merge(params)
        Debug.info "MaterialTag.arm text=#{p['text']}"
        builder = ->(entities) { build(entities, p) }
        PlacementTool.activate(builder)
      rescue StandardError => ex
        Debug.exception(ex, 'MaterialTag.arm')
      end

      private

      def build(entities, p)
        s    = [p['size'].to_f, 0.01].max
        font = p['font'].to_s.empty? ? Helpers::DEFAULT_FONT : p['font']
        sd   = p['side'] == 'Dot left' ? 1 : -1
        lead = p['leader'].to_f * s
        bh   = 12.4 * s; th = 4.55 * s; ext = 0.05 * s
        plan = p['plane'].to_s.start_with?('Plan')
        blk  = Helpers.black_mat(Sketchup.active_model)
        pt   = ->(x,z) { Helpers.pt(x, z) }

        grp      = entities.add_group
        grp.name = "MATERIAL TAG #{p['text']}"
        e        = grp.entities

        # Text (build first to measure width)
        tg = e.add_group; tg.name = "TAG TEXT #{p['text']}"
        tg.entities.add_3d_text(p['text'].to_s, TextAlignLeft, font, true, false,
                                Helpers.c(th), 0.0, 0.0, true, Helpers.c(ext))
        tg.entities.grep(Sketchup::Face).each do |f|
          if f.normal.z.abs > 0.99
            want = f.bounds.center.z > Helpers.c(ext)/2.0 ? 1 : -1
            f.reverse! if (f.normal.z > 0 ? 1 : -1) != want
          end
          f.material = blk; f.back_material = blk
        end
        tg.transform!(Geom::Transformation.rotation(ORIGIN, X_AXIS, 90.degrees))
        tw  = tg.bounds.width.to_cm
        bw  = [30.0*s, tw+6*s].max
        bx0 = sd > 0 ? lead : -lead - bw
        bx1 = bx0 + bw
        ctr = tg.bounds.center
        tg.transform!(Geom::Transformation.translation(
          Geom::Vector3d.new(Helpers.c((bx0+bx1)/2.0) - ctr.x, 0, -ctr.z)
        ))

        # Box
        bg = e.add_group; bg.name = 'TAG BOX'; b = bg.entities
        b.add_line(pt[bx0,-bh/2], pt[bx1,-bh/2]); b.add_line(pt[bx1,-bh/2], pt[bx1,bh/2])
        b.add_line(pt[bx1,bh/2],  pt[bx0,bh/2]);  b.add_line(pt[bx0,bh/2],  pt[bx0,-bh/2])

        # Leader line
        e.add_line(pt[0,0], pt[sd > 0 ? bx0 : bx1, 0])

        # Dot
        dg = e.add_group; dg.name = 'TAG DOT'
        ed = dg.entities.add_circle(pt[0,0], Y_AXIS, Helpers.c(1.4*s), 16)
        f  = dg.entities.add_face(ed)
        Helpers.paint_front(f, Sketchup.active_model)

        Helpers.place(grp, plan: plan, x: 0, y: 0, z: 0)
        grp
      end
    end
  end
end
