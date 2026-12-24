# encoding: UTF-8
# MSHK STD SHEET — Shared helpers used by all tools

module MSHK
  module Helpers
    DEFAULT_FONT = 'Acumin Pro'.freeze

    # Unit conversion
    def self.c(v);  v.to_f.cm;  end
    def self.pt(x, z); Geom::Point3d.new(c(x), 0, c(z)); end

    # Ensure a named layer/tag exists; optionally assign dashed line style
    def self.named_layer(model, name, dashed: false)
      layer = model.layers[name] || model.layers.add(name)
      if dashed
        begin
          ls = model.line_styles['Dash']
          layer.line_style = ls if ls && layer.line_style.nil?
        rescue StandardError => ex
          Debug.warn "named_layer dash skipped: #{ex.message}"
        end
      end
      layer
    end

    # Reuse or create a solid black material
    def self.black_mat(model)
      model.materials['MSHK_Black'] ||
        model.materials.add('MSHK_Black').tap { |m| m.color = Sketchup::Color.new(0, 0, 0) }
    end

    # Add 3D text into entity context e, return the wrapper group.
    # Faces are reversed so they face the viewer (+Y after XZ rotation).
    def self.add_3d_text(e, text, x, z, height_cm,
                         bold: false, align: :left,
                         font: DEFAULT_FONT, extrude: 0.0)
      s = text.to_s.strip
      return nil if s.empty?

      g = e.add_group
      g.entities.add_3d_text(s, TextAlignLeft, font, bold, false,
                             c(height_cm), 0.0, 0.0, true, extrude.to_f.cm)
      g.entities.grep(Sketchup::Face).each(&:reverse!)

      black = black_mat(Sketchup.active_model)
      g.material = black

      w  = g.bounds.width
      dx = case align
           when :center then -w / 2.0
           when :right  then -w
           else 0
           end

      g.transform!(
        Geom::Transformation.translation(Geom::Vector3d.new(c(x) + dx, 0, c(z))) *
        Geom::Transformation.rotation(ORIGIN, X_AXIS, 90.degrees)
      )
      g.name = "TXT #{s[0, 32]}"
      g
    end

    # Paint a face black and ensure it faces –Y (toward viewer in XZ plane)
    def self.paint_front(face, model)
      mat = black_mat(model)
      face.reverse! if face.normal.y > 0
      face.material      = mat
      face.back_material = mat
    end

    # Lookup-or-create a named group inside entity context e
    def self.named_group(e, name)
      e.grep(Sketchup::Group).find { |g| g.valid? && g.name == name } ||
        e.add_group.tap { |g| g.name = name }
    end

    # Apply front/plan orientation then XYZ translation to a group
    def self.place(group, plan:, x:, y:, z:)
      group.transform!(Geom::Transformation.rotation(ORIGIN, X_AXIS, -90.degrees)) if plan
      group.transform!(Geom::Transformation.translation(
        Geom::Vector3d.new(c(x), c(y), c(z))
      ))
    end
  end
end
