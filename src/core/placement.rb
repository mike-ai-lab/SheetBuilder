# encoding: UTF-8
# MSHK STD SHEET — Click-to-place cursor tool
#
# Usage:
#   MSHK::PlacementTool.activate(builder_proc)
#
# builder_proc : callable(entities) — builds geometry into a given Entities context.
#
# Flow:
#   activate   -> calls builder_proc into a ghost group that tracks the cursor.
#   MouseMove  -> translates ghost to cursor position (live preview).
#   Click      -> calls builder_proc again into a NEW permanent group at that point.
#                 Ghost stays so you can keep placing more instances.
#   Esc        -> erases ghost, returns to select tool.

module MSHK
  class PlacementTool

    def self.activate(builder_proc)
      Sketchup.active_model.select_tool(new(builder_proc))
    end

    def self.deactivate
      Sketchup.active_model.select_tool(nil)
    end

    def initialize(builder_proc)
      @builder = builder_proc
      @ghost   = nil
      @ip      = Sketchup::InputPoint.new
      Debug.info 'PlacementTool activated'
    end

    # ---------------------------------------------------------------- Tool API

    def activate
      build_ghost
      update_status
    end

    def deactivate(view)
      erase_ghost
      view.invalidate
      Debug.info 'PlacementTool deactivated'
    end

    def resume(view)
      update_status
      view.invalidate
    end

    def onMouseMove(_flags, x, y, view)
      @ip.pick(view, x, y)
      move_ghost(@ip.position)
      view.tooltip = @ip.tooltip
      view.invalidate
    end

    def onLButtonDown(_flags, x, y, view)
      @ip.pick(view, x, y)
      stamp(@ip.position)
      view.invalidate
    end

    def onKeyDown(key, _repeat, _flags, _view)
      if key == 27  # Esc
        self.class.deactivate
        return true
      end
      false
    end

    def draw(view)
      @ip.draw(view) if @ip.valid?
    end

    def getExtents
      bb = Geom::BoundingBox.new
      bb.add(@ghost.bounds) if @ghost&.valid?
      bb
    end

    # ---------------------------------------------------------------- private
    private

    # Build the ghost group — visible, sits at origin, moves with cursor.
    # Wrapped in its own operation so it can be undone cleanly on Esc.
    def build_ghost
      erase_ghost
      m = Sketchup.active_model
      m.start_operation('MSHK preview', true)
      g = m.active_entities.add_group
      g.name = '__MSHK_GHOST__'
      @builder.call(g.entities)
      @ghost = g
      m.commit_operation
    rescue StandardError => ex
      begin; Sketchup.active_model.abort_operation; rescue StandardError; end
      Debug.exception(ex, 'PlacementTool.build_ghost')
    end

    # Erase ghost — undo its operation so it leaves no trace in undo history.
    def erase_ghost
      return unless @ghost&.valid?
      m = Sketchup.active_model
      m.start_operation('MSHK preview erase', true)
      m.active_entities.erase_entities(@ghost)
      m.commit_operation
      @ghost = nil
    rescue StandardError
      @ghost = nil
    end

    # Translate ghost so its bounding-box min sits at point.
    def move_ghost(point)
      return unless @ghost&.valid?
      delta = point - @ghost.bounds.min
      return if delta.length < 1e-10
      @ghost.transform!(Geom::Transformation.translation(delta))
    rescue StandardError => ex
      Debug.exception(ex, 'PlacementTool.move_ghost')
    end

    # Stamp a permanent copy at point by rebuilding geometry fresh into a new group.
    # Ghost is NOT erased — it stays as the cursor preview for the next click.
    def stamp(point)
      m = Sketchup.active_model
      m.start_operation('MSHK Place', true)
      g = m.active_entities.add_group
      g.name = 'MSHK Object'
      @builder.call(g.entities)
      delta = point - g.bounds.min
      g.transform!(Geom::Transformation.translation(delta)) unless delta.length < 1e-10
      m.commit_operation
      Debug.info "Placed at #{point}"
    rescue StandardError => ex
      begin; Sketchup.active_model.abort_operation; rescue StandardError; end
      Debug.exception(ex, 'PlacementTool.stamp')
    end

    def update_status
      Sketchup.status_text = 'Click to place  |  Esc to finish'
    end
  end
end
