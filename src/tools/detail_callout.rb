# encoding: UTF-8
# MSHK STD SHEET — Detail Callout tool

module MSHK
  module Tools
    module DetailCallout
      extend self

      DEFAULTS = {
        'line1'    => 'DTL',  'line2'   => '03',
        'boundary_r' => '18.13', 'bubble_r' => '11.27',
        'angle'    => '154.5',   'dist'    => '49.83',
        'bubble_line' => 'Dashed', 'size'  => '1.0',
        'plane'    => 'Front (XZ)', 'font' => Helpers::DEFAULT_FONT
      }.freeze

      def arm(params)
        p = DEFAULTS.merge(params)
        Debug.info "DetailCallout.arm #{p['line1']} #{p['line2']}"
        builder = ->(entities) { build(entities, p) }
        PlacementTool.activate(builder)
      rescue StandardError => ex
        Debug.exception(ex, 'DetailCallout.arm')
      end

      private

      def build(entities, p)
        s    = [p['size'].to_f, 0.01].max
        font = p['font'].to_s.empty? ? Helpers::DEFAULT_FONT : p['font']
        rb   = p['boundary_r'].to_f * s
        rc   = p['bubble_r'].to_f * s
        ang  = p['angle'].to_f.degrees
        dist = [p['dist'].to_f * s, rb + rc + 1].max
        plan = p['plane'].to_s.start_with?('Plan')
        dir  = [Math.cos(ang), Math.sin(ang)]
        cb   = [0.0, 0.0]
        cc   = [dir[0]*dist, dir[1]*dist]

        pt = ->(x,z) { Helpers.pt(x, z) }
        m  = Sketchup.active_model
        dash_layer = Helpers.named_layer(m, 'MSHK-DASH-DetailCallout', dashed: true)

        grp      = entities.add_group
        grp.name = "DETAIL CALLOUT #{p['line1']} #{p['line2']}".strip
        e        = grp.entities

        # Boundary circle
        xb = Geom::Vector3d.new(dir[0], 0, dir[1])
        e.add_arc(pt[*cb], xb, Y_AXIS.reverse, Helpers.c(rb), 0, 2*Math::PI, 34)
         .each { |ed| ed.layer = dash_layer }

        # Bubble circle
        xc = Geom::Vector3d.new(-dir[0], 0, -dir[1])
        arcs = e.add_arc(pt[*cc], xc, Y_AXIS.reverse, Helpers.c(rc), 0, 2*Math::PI, 102)
        arcs.each { |ed| ed.layer = dash_layer } if p['bubble_line'] == 'Dashed'

        # Leader
        p1 = pt[cc[0]-dir[0]*rc, cc[1]-dir[1]*rc]
        p2 = pt[cb[0]+dir[0]*rb, cb[1]+dir[1]*rb]
        e.add_line(p1, p2)

        # Text labels
        [[p['line1'], -6.61, 3.20], [p['line2'], -4.91, -2.40]].each do |str, ox, oz|
          next if str.to_s.strip.empty?
          Helpers.add_3d_text(e, str, cc[0]+ox*s, cc[1]+oz*s, 3.5, bold: true, font: font)
        end

        Helpers.place(grp, plan: plan, x: 0, y: 0, z: 0)
        grp
      end
    end
  end
end
