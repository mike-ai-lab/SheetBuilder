# encoding: UTF-8
# MSHK STD SHEET — Break Line tool

module MSHK
  module Tools
    module LineBreak
      extend self

      DEFAULTS = {
        'length'    => '110.63', 'direction' => 'Vertical',
        'zigzags'   => 'Both ends', 'size'   => '1.0',
        'plane'     => 'Front (XZ)'
      }.freeze

      def arm(params)
        p = DEFAULTS.merge(params)
        Debug.info "LineBreak.arm length=#{p['length']}"
        builder = ->(entities) { build(entities, p) }
        PlacementTool.activate(builder)
      rescue StandardError => ex
        Debug.exception(ex, 'LineBreak.arm')
      end

      private

      def build(entities, p)
        s    = [p['size'].to_f, 0.01].max
        plan = p['plane'].to_s.start_with?('Plan')
        horiz = p['direction'] == 'Horizontal'
        l    = [p['length'].to_f, 30.0/s].max * s
        pt   = ->(x,z) { Helpers.pt(x,z) }

        grp      = entities.add_group
        grp.name = 'BREAK LINE'
        e        = grp.entities

        zig = ->(z0) {
          a=pt[0,z0]; b=pt[4.39*s, z0+3.93*s]
          c2=pt[-5.3*s, z0+3.93*s]; d=pt[0, z0+8.12*s]
          e.add_line(a,b); e.add_line(b,c2); e.add_line(c2,d)
          z0 + 8.12*s
        }

        lo = p['zigzags'] != 'End only'
        hi = p['zigzags'] != 'Start only'
        z  = 0.0

        if lo
          e.add_line(pt[0,0], pt[0, 7.19*s])
          z = zig[7.19*s]
        end
        top_start = hi ? l - 5.55*s - 8.12*s : l
        e.add_line(pt[0,z], pt[0, top_start])
        if hi
          zt = zig[top_start]
          e.add_line(pt[0,zt], pt[0,l])
        end

        grp.transform!(Geom::Transformation.rotation(ORIGIN, Y_AXIS, 90.degrees)) if horiz
        Helpers.place(grp, plan: plan, x: 0, y: 0, z: 0)
        grp
      end
    end
  end
end
