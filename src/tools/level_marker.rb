# encoding: UTF-8
# MSHK STD SHEET — Level Marker tool

module MSHK
  module Tools
    module LevelMarker
      extend self

      DEFAULTS = {
        'label'  => 'FFL ±0', 'line_length' => '29.2', 'side'  => 'Left',
        'size'   => '1.0',    'plane'        => 'Front (XZ)',
        'font'   => Helpers::DEFAULT_FONT
      }.freeze

      def arm(params)
        p = DEFAULTS.merge(params)
        Debug.info "LevelMarker.arm label=#{p['label']}"
        builder = ->(entities) { build(entities, p) }
        PlacementTool.activate(builder)
      rescue StandardError => ex
        Debug.exception(ex, 'LevelMarker.arm')
      end

      private

      def build(entities, p)
        s    = [p['size'].to_f, 0.01].max
        font = p['font'].to_s.empty? ? Helpers::DEFAULT_FONT : p['font']
        sd   = p['side'] == 'Left' ? -1 : 1
        plan = p['plane'].to_s.start_with?('Plan')
        blk  = Helpers.black_mat(Sketchup.active_model)
        pt   = ->(x,z) { Helpers.pt(x,z) }

        grp      = entities.add_group
        grp.name = "LEVEL #{p['label']}"
        e        = grp.entities

        sym    = e.add_group; sym.name = 'LEVEL SYMBOL'
        dl     = sym.entities.add_line(pt[0,0], pt[sd * p['line_length'].to_f * s, 0])
        dl_layer = Helpers.named_layer(Sketchup.active_model, 'MSHK-LEVEL-DASHED', dashed: true)
        dl.layer = dl_layer if dl

        tri = sym.entities.add_group; tri.name = 'LEVEL TRIANGLE'
        f   = tri.entities.add_face(pt[-3*s, 2.6*s], pt[3*s, 2.6*s], pt[0, 0])
        Helpers.paint_front(f, Sketchup.active_model)

        # Text label — 3D text, positioned beside triangle
        tx = sd < 0 ? 4.04*s : -4.04*s - 12*s
        Helpers.add_3d_text(e, p['label'].to_s, tx, 2.6*s, 3.6, bold: false, font: font)

        Helpers.place(grp, plan: plan, x: 0, y: 0, z: 0)
        grp
      end
    end
  end
end
