# ============ IAMS CHAIN DIMENSIONS v2.2 – complete, standalone ============
module IAMS_ChainDim
  # clean out any older/mixed version loaded earlier in this session
  [:Tool, :DEFAULTS, :PREF, :FIELDS, :GRP_TAG, :TXT_TAG].each do |c|
    send(:remove_const, c) if const_defined?(c, false)
  end

  PREF    = 'IAMS_ChainDim_v2'.freeze
  GRP_TAG = 'DWG-SHEET TEST Annotation'.freeze
  TXT_TAG = 'STD-ANN Annotation Library (ALWAYS ON)'.freeze
  DEFAULTS = [
    [:scale,  'Overall scale (multiplies all sizes)', 1.0,   ''],
    [:tick,   'End tick size (cm)',                   3.16,  ''],
    [:tgap,   'Text gap in dim line (cm, 0 = auto)',  0.0,   ''],
    [:toff,   'Text offset from dim line (cm)',       3.9,   ''],
    [:egap,   'Extension gap from object (cm)',       1.0,   ''],
    [:eover,  'Extension overshoot (cm)',             1.5,   ''],
    [:ovr,    'Overall dim distance (cm)',            17.0,  ''],
    [:ttype,  'Text type',                'Screen text',       'Screen text|3D text'],
    [:th,     '3D text height (cm)',                  3.0,   ''],
    [:mult,   'Value multiplier (1 = mm)',            1.0,   ''],
    [:dir,    'Direction',                'Auto',              'Auto|Horizontal|Vertical'],
    [:overall,'Overall dim on Enter',     'Yes',               'Yes|No'],
    [:place,  'Place dimensions',         'Inside open group', 'Inside open group|Top level']
  ].freeze

  def self.load_opts
    DEFAULTS.map do |k, _, d, _|
      raw = Sketchup.read_default(PREF, k.to_s, nil)
      v = if raw.nil? || raw.to_s.strip.empty? then d
          elsif d.is_a?(Numeric) then raw.to_f
          else raw.to_s
          end
      [k, v]
    end.to_h
  end
  def self.save_opts(o); o.each { |k, v| Sketchup.write_default(PREF, k.to_s, v.to_s) }; end
  def self.reset
    DEFAULTS.each { |k, _, d, _| Sketchup.write_default(PREF, k.to_s, d.to_s) }
    Sketchup.status_text = 'Chain Dimensions: reset to sample defaults'
  end

  def self.start
    o = load_opts
    r = UI.inputbox(DEFAULTS.map { |f| f[1] } + ['Settings'],
                    DEFAULTS.map { |f| o[f[0]].to_s } + ['Use these'],
                    DEFAULTS.map { |f| f[3] } + ['Use these|Reset to sample defaults'],
                    'Chain Dimensions')
    return unless r
    if r.last == 'Reset to sample defaults'
      reset; return start
    end
    DEFAULTS.each_with_index { |f, i| o[f[0]] = f[2].is_a?(Numeric) ? r[i].to_f : r[i].to_s }
    o[:scale] = 1.0  if o[:scale] <= 0
    o[:mult]  = 1.0  if o[:mult].zero?
    o[:tick]  = 3.16 if o[:tick] <= 0
    save_opts(o)
    Sketchup.active_model.select_tool(Tool.new(o))
  end

  def self.layer(n); m = Sketchup.active_model; m.layers[n] || m.layers.add(n); end
  def self.black
    m = Sketchup.active_model
    m.materials['AnnBlack'] || m.materials.add('AnnBlack').tap { |x| x.color = Sketchup::Color.new(0, 0, 0) }
  end

  class Tool
    MSG = ['Click FIRST point',
           'Click SECOND point  |  Backspace = back',
           'Click to place the dimension line  |  Backspace = back',
           'Click NEXT point  |  Backspace undo · Shift+Backspace redo  |  Enter = finish + overall · Esc = finish'].freeze
    MAC = Sketchup.platform == :platform_osx
    BACKSPACE = MAC ? [8, 51, 127] : [8]

    def initialize(o); @o = o; @k = o[:scale]; reset; end
    def activate; @ip = Sketchup::InputPoint.new; reset; status; end
    def deactivate(view); view.invalidate; end
    def resume(view); status; view.invalidate; end
    def status; Sketchup.status_text = MSG[@state]; end
    def reset
      @pts = []; @state = 0; @L = nil; @grp = nil; @hist = []; @redo = []; @hover = nil; @shift = false
    end

    # ---------- helpers ----------
    def cm(v); v.to_f.cm * @k; end
    def dt(p, v); p.x * v.x + p.y * v.y + p.z * v.z; end
    def vs(v, s); Geom::Vector3d.new(v.x * s, v.y * s, v.z * s); end
    def mk(s, t)
      Geom::Point3d.new(@a.x * s + @p.x * t + @n.x * @nc, @a.y * s + @p.y * t + @n.y * @nc,
                        @a.z * s + @p.z * t + @n.z * @nc)
    end
    def three?; @o[:ttype].to_s.start_with?('3D'); end
    def val(d); (d.abs.to_mm * @o[:mult]).round.to_s; end

    def setup_plane(view)
      d = view.camera.direction; ax = [d.x.abs, d.y.abs, d.z.abs]
      @u, @v, @n = case ax.index(ax.max)
                   when 1 then [X_AXIS.clone, Z_AXIS.clone, Y_AXIS.clone]
                   when 2 then [X_AXIS.clone, Y_AXIS.clone, Z_AXIS.clone]
                   else        [Y_AXIS.clone, Z_AXIS.clone, X_AXIS.clone]
                   end
      @u = @u.reverse if dt(d, @u * @v) > 0
    end

    def out_for(l)
      q = @pts.map { |pt| dt(pt, @p) }
      l >= q.max ? 1 : (l <= q.min ? -1 : (l >= q.sum / q.size ? 1 : -1))
    end

    # ---------- geometry (world coordinates) ----------
    def ext(pt, l)
      s = dt(pt, @a); q = dt(pt, @p); g = cm(@o[:egap]); sg = l >= q ? 1 : -1
      return [] if (l - q).abs <= g
      [[mk(s, q + sg * g), mk(s, l + sg * cm(@o[:eover]))]]
    end

    def dimline(s1, s2, l, out)
      sa, sb = [s1, s2].minmax; mid = (sa + sb) / 2.0
      str = val(s2 - s1); n = str.length
      tw = three? ? 0.62 * cm(@o[:th]) * n : cm(1.2) * n
      gap = if @o[:tgap] > 0 then cm(@o[:tgap])
            elsif @vert then three? ? cm(@o[:th]) + cm(8.7) : cm(11.7)
            else three? ? tw + cm(4) : cm(4) * n + cm(4)
            end
      lines = []
      if sb - sa > gap + cm(2)
        lines << [mk(sa, l), mk(mid - gap / 2, l)] << [mk(mid + gap / 2, l), mk(sb, l)]
      else
        lines << [mk(sa, l), mk(sb, l)]
      end
      h = cm(@o[:tick]) / 2.0; dv = vs(@u, h) + vs(@v, h)
      [sa, sb].each { |s| c = mk(s, l); lines << [c - dv, c + dv] }
      toff = cm(@o[:toff])
      if @vert
        center = mk(mid, l + out * (toff + tw / 2))
        anchor = out < 0 ? mk(mid + cm(0.25), l - toff - tw) : mk(mid + cm(0.25), l + toff)
      else
        center = mk(mid, l)
        anchor = mk(mid - cm(1.33) * n, l + cm(0.5))
      end
      [lines, { str: str, center: center, anchor: anchor }]
    end

    def seg(a_pt, b_pt, l, out, with_a)
      lines = []
      lines += ext(a_pt, l) if with_a
      lines += ext(b_pt, l)
      dl, txt = dimline(dt(a_pt, @a), dt(b_pt, @a), l, out)
      [lines + dl, txt]
    end

    # ---------- writing into the model ----------
    def container
      m = Sketchup.active_model
      return @grp.entities if @grp && @grp.valid?
      top = @o[:place].to_s.start_with?('Top')
      parent = top ? m.entities : m.active_entities
      etr = top ? Geom::Transformation.new : (m.edit_transform || Geom::Transformation.new)
      @grp = parent.add_group
      @grp.transformation = Geom::Transformation.new(@pts[0].transform(etr.inverse))
      @grp.name = "DIMS #{Time.now.strftime('%H%M%S')}"
      @grp.layer = IAMS_ChainDim.layer(GRP_TAG)
      @to_local = (etr * @grp.transformation).inverse
      @grp.entities
    end

    def write(lines, txt)
      e = container; made = []
      lines.each { |a, b| ed = e.add_line(a.transform(@to_local), b.transform(@to_local)); made << ed if ed }
      if three?
        tg = e.add_group; made << tg
        tg.entities.add_3d_text(txt[:str], TextAlignLeft, 'Arial', false, false, cm(@o[:th]), 0.0, 0.0, true, 0.0)
        mat = IAMS_ChainDim.black
        tg.entities.grep(Sketchup::Face).each { |f| f.material = mat; f.back_material = mat }
        w = tg.bounds.width; h = tg.bounds.height
        ul = @u.transform(@to_local).normalize; vl = @v.transform(@to_local).normalize
        c = txt[:center].transform(@to_local)
        org = c.offset(vs(ul, -w / 2) + vs(vl, -h / 2))
        tg.transformation = Geom::Transformation.axes(org, ul, vl, ul * vl)
        tg.layer = IAMS_ChainDim.layer(TXT_TAG)
      else
        t = e.add_text(txt[:str], txt[:anchor].transform(@to_local))
        if t then t.layer = IAMS_ChainDim.layer(TXT_TAG); made << t end
      end
      made
    end

    def commit_last
      m = Sketchup.active_model
      m.start_operation('Chain Dimension', true)
      i = @pts.size - 2
      made = write(*seg(@pts[i], @pts[i + 1], @L, @out, i.zero?))
      m.commit_operation
      @hist << { pt: @pts[-1], L: @L, out: @out, a: @a, p: @p, vert: @vert, ents: made }
    rescue StandardError => ex
      m.abort_operation; puts "ChainDim error: #{ex.message}"
    end

    def add_overall
      m = Sketchup.active_model
      m.start_operation('Overall Dimension', true)
      l2 = @L + @out * cm(@o[:ovr]); s = @pts.map { |pt| dt(pt, @a) }
      lines = [s.min, s.max].map { |sv| [mk(sv, @L), mk(sv, l2 + @out * cm(@o[:eover]))] }
      dl, txt = dimline(s.min, s.max, l2, @out)
      write(lines + dl, txt)
      m.commit_operation
    rescue StandardError => ex
      m.abort_operation; puts "ChainDim overall error: #{ex.message}"
    end

    def finish(overall)
      add_overall if overall && @o[:overall] == 'Yes' && @pts.size > 2 && @grp && @grp.valid?
      reset; status
    end

    # ---------- Backspace undo / Shift+Backspace redo ----------
    def undo_step
      if @state == 3 && !@hist.empty?
        h = @hist.pop
        m = Sketchup.active_model
        m.start_operation('Undo Chain Dimension', true)
        live = h[:ents].select(&:valid?)
        @grp.entities.erase_entities(live) if @grp && @grp.valid? && !live.empty?
        m.commit_operation
        @redo << h; @pts.pop
        @state = 1 if @pts.size == 1
      elsif @state == 2 then @pts.pop; @state = 1
      elsif @state == 1 then reset
      end
    end

    def redo_step
      return if @redo.empty? || ![1, 3].include?(@state)
      h = @redo.pop
      @a, @p, @vert, @L, @out = h[:a], h[:p], h[:vert], h[:L], h[:out]
      @pts << h[:pt]; commit_last; @state = 3
    end

    # ---------- input ----------
    def onMouseMove(flags, x, y, view)
      @ip.pick(view, x, y)
      @hover = @ip.valid? ? @ip.position : nil
      if @state == 2 && !@ip.vertex && !@ip.edge
        q = Geom.intersect_line_plane(view.pickray(x, y), [@pts[0], @n]); @hover = q if q
      end
      view.tooltip = @ip.tooltip if @ip.valid?
      view.invalidate
    end

    def onLButtonDown(flags, x, y, view)
      return unless @hover
      case @state
      when 0
        setup_plane(view)
        @pts = [@hover.clone]; @nc = dt(@hover, @n); @state = 1; @redo.clear
      when 1
        p2 = @hover.clone; d = p2 - @pts[0]
        @a = case @o[:dir]
             when 'Horizontal' then @u
             when 'Vertical'   then @v
             else dt(d, @u).abs >= dt(d, @v).abs ? @u : @v
             end
        @vert = (@a == @v); @p = @vert ? @u : @v
        return if (dt(p2, @a) - dt(@pts[0], @a)).abs < 0.01
        @pts << p2; @state = 2; @redo.clear
      when 2
        @L = dt(@hover, @p); @out = out_for(@L)
        commit_last; @state = 3
      when 3
        pn = @hover.clone
        return if (dt(pn, @a) - dt(@pts[-1], @a)).abs < 0.01
        @pts << pn; @redo.clear; commit_last
      end
      status; view.invalidate
    end

    def onKeyDown(key, repeat, flags, view)
      @shift = true if key == VK_SHIFT
      if BACKSPACE.include?(key)
        sh = @shift || (flags & CONSTRAIN_MODIFIER_MASK) != 0
        sh ? redo_step : undo_step
        status; view.invalidate
        return true
      end
      false
    end
    def onKeyUp(key, repeat, flags, view); @shift = false if key == VK_SHIFT; false; end
    def onReturn(view); finish(true); view.invalidate; end
    def onCancel(reason, view); finish(false); view.invalidate; end

    # ---------- ghost preview ----------
    def draw(view)
      @ip.draw(view) if @ip.valid? && @ip.display?
      return unless @hover && !@pts.empty?
      view.line_width = 1
      view.drawing_color = Sketchup::Color.new(220, 0, 0)
      case @state
      when 1
        view.line_stipple = '-'; view.draw(GL_LINES, [@pts[0], @hover]); return
      when 2
        l = dt(@hover, @p); lines, txt = seg(@pts[0], @pts[1], l, out_for(l), true)
      when 3
        return if (dt(@hover, @a) - dt(@pts[-1], @a)).abs < 0.01
        lines, txt = seg(@pts[-1], @hover, @L, @out, false)
      end
      view.line_stipple = ''
      view.draw(GL_LINES, lines.flatten)
      view.draw_text(view.screen_coords(three? ? txt[:center] : txt[:anchor]), txt[:str],
                     color: Sketchup::Color.new(220, 0, 0))
    end

    def getExtents
      bb = Sketchup.active_model.bounds.clone
      @pts.each { |pt| bb.add(pt) }; bb.add(@hover) if @hover
      bb
    end
  end
end

unless $iams_chaindim_menu
  UI.menu('Extensions').add_item('IAMS Chain Dimensions') { IAMS_ChainDim.start }
  $iams_chaindim_menu = true
end
IAMS_ChainDim.start