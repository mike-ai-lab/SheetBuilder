# encoding: UTF-8
# Sheet Builder - builds detailing sheets (frame, view slots, title block strip)
# in the format of "KITCHEN FIT-OUT / JOINERY UNITS" sample sheet.
# Menu: Extensions > Sheet Builder > New Sheet...
# Version: 1.1.0
require 'sketchup.rb'

module IAMS
  module SheetBuilder
    VERSION = '1.1.0'.freeze
    PREF = 'IAMS_SheetBuilder'.freeze
    DEF = {
      project: 'KITCHEN FIT-OUT', project_sub: 'JOINERY UNITS', client: 'PRIVATE CLIENT',
      designer: 'I.A. MUHAMMAD SHKEIR', drawn: 'I.A.M.S.', checked: '-', approved: '-',
      drawing: 'DETAILING - JOINERY UNITS', dwg_no: 'A2-05', sheet_no: '01 / 01',
      issue_date: '18/12/2026', scale: 'AS INDICATED @ A2', revision: 'P02', status: 'FOR REVIEW',
      views: 'FRONT ELEVATION@1:20;FRONT INTERIOR@1:20;SECTION A@1:20;ISOMETRIC - OPEN@NTS;FRONT ELEVATION@1:20;FRONT INTERIOR@1:20;SECTION B@1:20;ISOMETRIC - OPEN@NTS',
      cols: '4', offset_x: '0',
      notes: 'ALL DIMENSIONS IN MM.;VERIFY ALL DIMS ON SITE.;FRONTS 18MM, CARCASS 18MM.;HANDLE-LESS CHANNELS|WHERE SHOWN.;ALL EDGES LIPPED /|EDGE-BANDED TO MATCH.',
      materials: 'M00=LIFT-UP FRONTS,|BLACK MATT=45,45,45;WD01=WALNUT VENEER,|18 MDF FRONTS,|MATT LACQUER=125,98,72;WD02=CARCASS BOARD 18MM|TAUPE, SIDES + DECKS|WALNUT EDGE BANDING=196,186,178;MT01=ANODISED ALUMINIUM|HANDLE-LESS CHANNEL|MATT BLACK FINISH=55,55,55',
      hardware: 'HW01=DRAWER RUNNERS,|FULL-EXT. SOFT-CLOSE;HW05=CONCEALED HINGES,|SOFT-CLOSE;HW06=LIFT-UP MECHANISM,|SOFT-CLOSE;HW04=PLINTH LEGS + CLIPS;LT01=LED PROFILE 17x7 ALU|OPAL DIFFUSER, 3000K',
      revlog: 'P01,30/11/2026,FOR REVIEW;P02,18/12/2026,FOR REVIEW'
    }.freeze

    P1 = [[:project, 'Project'], [:project_sub, 'Project subtitle'], [:client, 'Client'],
          [:designer, 'Designer'], [:drawn, 'Drawn'], [:checked, 'Checked'], [:approved, 'Approved']].freeze
    P2 = [[:drawing, 'Drawing title'], [:dwg_no, 'Dwg No.'], [:sheet_no, 'Sheet (e.g. 01 / 03)'],
          [:issue_date, 'Issue date'], [:scale, 'Scale'], [:revision, 'Revision'], [:status, 'Status'],
          [:views, 'Views  (TITLE@SCALE ; ...)'], [:cols, 'Views per row'], [:offset_x, 'Insert X offset (cm)']].freeze
    P3 = [[:notes, 'General notes  (; = new note, | = new line)'],
          [:materials, 'Materials  (TAG=line|line=R,G,B ; ...)'],
          [:hardware, 'Hardware  (TAG=line|line ; ...)'],
          [:revlog, 'Revision log  (REV,DATE,DESC ; ...)']].freeze

    def self.val(k)
      Sketchup.read_default(PREF, k.to_s, DEF[k]).to_s
    end

    def self.dialog(title, fields)
      r = UI.inputbox(fields.map { |f| f[1] }, fields.map { |f| val(f[0]) }, title)
      return nil unless r
      h = {}
      fields.each_with_index do |f, i|
        h[f[0]] = r[i].to_s
        Sketchup.write_default(PREF, f[0].to_s, r[i].to_s)
      end
      h
    end

    def self.new_sheet
      d = {}
      [['Sheet Builder 1/3 - Project Info', P1], ['Sheet Builder 2/3 - Sheet & Views', P2],
       ['Sheet Builder 3/3 - Notes & Schedules', P3]].each do |t, f|
        r = dialog(t, f)
        return unless r
        d.merge!(r)
      end
      Builder.new(d).start
    end

    def self.reset
      DEF.each { |k, v| Sketchup.write_default(PREF, k.to_s, v) }
      Sketchup.status_text = 'Sheet Builder: fields reset to sample defaults'
    end

    class Builder
      W = 819.8; H = 1159.4; M = 10.0; SX = 689.9; SR = W - M; PER_TICK = 4

      def initialize(d)
        @d = d; @tasks = []; @i = 0
      end

      def pt(x, z); Geom::Point3d.new(x.to_f.cm, 0, z.to_f.cm); end
      def line(e, x1, z1, x2, z2); e.add_line(pt(x1, z1), pt(x2, z2)); end
      def rect(e, x1, z1, x2, z2)
        line(e, x1, z1, x2, z1); line(e, x2, z1, x2, z2); line(e, x2, z2, x1, z2); line(e, x1, z2, x1, z1)
      end
      def circ(e, x, z, r); e.add_circle(pt(x, z), Y_AXIS, r.to_f.cm, 24); end

      def named_group(name)
        g = @e.grep(Sketchup::Group).find { |x| x.valid? && x.name == name }
        unless g
          g = @e.add_group
          g.name = name
        end
        g
      end

      def txt(e, s, x, z, h, bold = false, al = :left)
        s = s.to_s.strip
        return nil if s.empty?
        g = e.add_group
        g.entities.add_3d_text(s, TextAlignLeft, 'Acumin Pro', bold, false, h.to_f.cm, 0.0, 0.0, true, 0.0)
        g.entities.grep(Sketchup::Face).each(&:reverse!)
        black = Sketchup.active_model.materials['SB_Black'] || Sketchup.active_model.materials.add('SB_Black')
        black.color = Sketchup::Color.new(0, 0, 0)
        g.material = black
        w = g.bounds.width
        dx = al == :center ? -w / 2.0 : (al == :right ? -w : 0)
        g.transform!(Geom::Transformation.translation(Geom::Vector3d.new(x.to_f.cm + dx, 0, z.to_f.cm)) *
                     Geom::Transformation.rotation(ORIGIN, X_AXIS, 90.degrees))
        g.name = "TXT #{s[0, 32]}"
        g
      end

      def swatch(e, x1, z1, x2, z2, rgb, tag)
        g = e.add_group
        f = g.entities.add_face(pt(x1, z1), pt(x2, z1), pt(x2, z2), pt(x1, z2))
        mats = Sketchup.active_model.materials
        mat = mats["SB_#{tag}"] || mats.add("SB_#{tag}")
        c = rgb.to_s.split(',').map(&:to_i)
        mat.color = Sketchup::Color.new(*c) if c.size == 3
        begin; f.pushpull(0.1.cm); rescue StandardError; end
        g.material = mat
        g.name = "SWATCH #{tag}"
      end

      def list(k); @d[k].to_s.split(';').map(&:strip).reject(&:empty?); end
      def items(k)
        list(k).map { |s| a = s.split('='); [a[0].to_s.strip, a[1].to_s.split('|').map(&:strip), a[2]] }
      end
      def task_at(*a, &b); @tasks << lambda { b.call(*a) }; end

      def start
        plan
        @total = @tasks.size
        tick
      end

      def tick; UI.start_timer(0.01, false) { step }; end

      def step
        m = Sketchup.active_model
        m.start_operation('Sheet Builder: New Sheet', true, false, @i > 0)
        PER_TICK.times do
          break if @i >= @tasks.size
          @tasks[@i].call
          @i += 1
        end
        m.commit_operation
        Sketchup.status_text = "Sheet Builder: building #{@i}/#{@total}"
        @i < @tasks.size ? tick : finish
      rescue StandardError => ex
        begin; m.abort_operation; rescue StandardError; end
        Sketchup.status_text = "Sheet Builder error: #{ex.message}"
        puts ex.full_message
      end

      def finish
        m = Sketchup.active_model
        m.selection.clear
        m.selection.add(@sheet) if @sheet && @sheet.valid?
        @tasks = nil
        Sketchup.status_text = "Sheet Builder: #{@sheet.name} done"
      end

      def plan
        d = @d
        @tasks << lambda {
          @sheet = Sketchup.active_model.active_entities.add_group
          @sheet.name = "SHEET #{d[:dwg_no]} | #{d[:drawing]}"
          @sheet.transform!(Geom::Transformation.translation(Geom::Vector3d.new(d[:offset_x].to_f.cm, 0, 0)))
          @e = @sheet.entities
          rect(@e, 0, 0, W, H); rect(@e, M, M, W - M, H - M); line(@e, SX, M, SX, H - M)
        }
        plan_views
        plan_strip
      end

      def plan_views
        vs = list(:views)
        return if vs.empty?
        c = [@d[:cols].to_i, 1].max
        r = (vs.size.to_f / c).ceil
        cw = (SX - M) / c; ch = (H - 2 * M) / r
        vs.each_with_index do |v, i|
          task_at(v, i) do |vv, ii|
            t, sc = vv.split('@').map(&:strip)
            col = ii % c; row = ii / c
            x0 = M + col * cw; zt = H - M - row * ch; zb = zt - ch
            num = format('%02d', ii + 1)
            g = @e.add_group; g.name = "VIEW TITLE #{num} - #{t}"
            ge = g.entities; zl = zb + 20; cx = x0 + 22
            circ(ge, cx, zl, 6.5)
            txt(ge, num, cx, zl - 1.8, 3.6, true, :center)
            tg = txt(named_group('VIEW TITLES').entities, t.to_s.upcase, cx + 11, zl + 2, 4.2, true)
            tw = tg ? tg.bounds.width.to_cm : 40
            line(ge, cx + 6.5, zl, cx + 11 + [tw + 12, 55].max, zl)
            txt(named_group('VIEW TITLES').entities, (sc.nil? || sc.empty?) ? 'NTS' : sc, cx + 11, zl - 8, 3.6, true)
            s = @e.add_group; s.name = "VIEW SLOT #{num} - #{t}"
            s.entities.add_cpoint(pt(x0 + 8, zl + 12)); s.entities.add_cpoint(pt(x0 + cw - 8, zt - 8))
          end
        end
      end

      def plan_strip
        d = @d; x = SX + 6; mid = SX + (SR - SX) / 2.0
        notes = list(:notes).map { |n| n.split('|').map(&:strip) }
        mats = items(:materials); hws = items(:hardware)
        revs = list(:revlog).map { |r| r.split(',').map(&:strip) }
        mh = mats.map { |_, ls, _| [42, ls.size * 10 + 12].max }
        hh = hws.map { |_, ls, _| [23, ls.size * 10 + 5].max }
        nl = notes.flatten.size
        req = 55 + 45 + 36 * 4 + (22 + nl * 8.4) + (14 + mh.sum) + (14 + hh.sum) + (14 + 5 * 17) + (14 + 13 * (1 + revs.size) + 26)
        f = [1.0, ((H - 2 * M) - 100) / req].min
        o = lambda { |v| v * f }
        sep = lambda { |yy| line(@e, SX, yy, SR, yy) }
        hdr = lambda { |t, yy|
          txt(named_group('SECTION TITLES').entities, t, x, yy - o[14] + 3, 4.4, true)
          line(@e, SX, yy - o[13], SR, yy - o[13]); line(@e, SX, yy - o[14], SR, yy - o[14])
        }
        y = H - M
        task_at(y) do |t|
          txt(@e, 'PROJECT', x, t - o[12], 3.2, true)
          txt(@e, d[:project], x, t - o[27], 7.5, true)
          txt(@e, d[:project_sub], x, t - o[40], 4.8)
          sep[t - o[55]]
        end
        y -= o[55]
        task_at(y) do |t|
          txt(@e, 'CLIENT', x, t - o[12], 3.2, true); txt(@e, d[:client], x, t - o[26], 4.8); sep[t - o[45]]
        end
        y -= o[45]
        [['DESIGNER', d[:designer]], ['DRAWING', d[:drawing]]].each do |lb, vl|
          task_at(y, lb, vl) do |t, l, v|
            txt(@e, l, x, t - o[12], 3.2, true); txt(@e, v, x, t - o[25], 4.8); sep[t - o[36]]
          end
          y -= o[36]
        end
        [['ISSUE DATE', d[:issue_date], 'SCALE', d[:scale], true], ['REVISION', d[:revision], 'STATUS', d[:status], false]].each do |a|
          task_at(y, a) do |t, (l1, v1, l2, v2, first)|
            line(@e, mid, t, mid, t - o[72]) if first
            txt(@e, l1, x, t - o[12], 3.2, true); txt(@e, v1, x, t - o[25], 4.2, true)
            txt(@e, l2, mid + 6, t - o[12], 3.2, true); txt(@e, v2, mid + 6, t - o[25], 3.4, true)
            sep[t - o[36]]
          end
          y -= o[36]
        end
        task_at(y) do |t|
          hdr['GENERAL NOTES', t]
          z = t - o[24]
          notes.each_with_index do |ls, i|
            ls.each_with_index { |l, j| txt(@e, j.zero? ? "#{i + 1}. #{l}" : l, x, z, 3.6, true); z -= o[8.4] }
          end
          sep[t - o[22 + nl * 8.4]]
        end
        y -= o[22 + nl * 8.4]
        task_at(y) { |t| hdr['MATERIAL & FINISHES SCHEDULE', t] }
        y -= o[14]
        mats.each_with_index do |(tag, ls, rgb), i|
          task_at(y, tag, ls, rgb, mh[i]) do |t, tg, lines, col, h|
            txt(@e, tg, x, t - o[10], 4.2, true)
            swatch(@e, x, t - o[30], x + 16, t - o[14], col, tg)
            line(@e, SX + 28, t, SX + 28, t - o[h])
            lines.each_with_index { |l, j| txt(@e, l, SX + 33, t - o[10] - j * o[10], 3.8, true) }
            sep[t - o[h]]
          end
          y -= o[mh[i]]
        end
        task_at(y) { |t| hdr['HARDWARE SCHEDULE', t] }
        y -= o[14]
        hws.each_with_index do |(tag, ls, _), i|
          task_at(y, tag, ls, hh[i]) do |t, tg, lines, h|
            txt(@e, tg, x, t - o[h] / 2.0 - 2, 4.0, true)
            line(@e, SX + 28, t, SX + 28, t - o[h])
            lines.each_with_index { |l, j| txt(@e, l, SX + 33, t - o[9] - j * o[10], 3.8, true) }
            sep[t - o[h]]
          end
          y -= o[hh[i]]
        end
        task_at(y) do |t|
          hdr['LEGEND', t]
          t2 = t - o[14]; rh = o[17]
          line(@e, SX + 28, t2, SX + 28, t2 - 5 * rh)
          labels = ['SECTION MARKER', 'DETAIL CALLOUT', 'DETAIL BOUNDARY', 'VIEW TITLE + NUMBER', 'MATERIAL / ITEM TAG']
          labels.each_with_index do |lb, i|
            zm = t2 - rh * (i + 0.5); cx = SX + 14
            case i
            when 0 then circ(@e, cx, zm, 5); txt(@e, 'A', cx, zm - 2, 4.0, true, :center)
            when 1
              circ(@e, cx, zm, 5); line(@e, cx - 5, zm, cx + 5, zm)
              txt(@e, '07', cx, zm + 1, 2.2, true, :center); txt(@e, 'A2', cx, zm - 3.4, 2.2, true, :center)
            when 2
              x1 = SX + 5; x2 = SX + 23; z1 = zm - 3.5; z2 = zm + 3.5
              xx = x1
              while xx < x2
                xe = [xx + 2, x2].min; line(@e, xx, z1, xe, z1); line(@e, xx, z2, xe, z2); xx += 3.5
              end
              line(@e, x1, z1 + 0.5, x1, z1 + 2.5); line(@e, x1, z2 - 2.5, x1, z2 - 0.5)
              line(@e, x2, z1 + 0.5, x2, z1 + 2.5); line(@e, x2, z2 - 2.5, x2, z2 - 0.5)
            when 3
              circ(@e, SX + 9, zm, 4); line(@e, SX + 13, zm, SX + 25, zm)
              txt(@e, '01', SX + 9, zm - 1.2, 2.4, true, :center)
            when 4
              rect(@e, SX + 5, zm - 3, SX + 24, zm + 3); txt(@e, 'WD01', SX + 14.5, zm - 1.3, 2.6, true, :center)
            end
            txt(@e, lb, SX + 33, zm - 1.6, 3.6, true)
            sep[t2 - rh * (i + 1)]
          end
        end
        y -= o[14 + 5 * 17]
        task_at(y) do |t|
          hdr['REVISION LOG', t]
          rh = o[13]; t2 = t - o[14]
          cols = [SX, SX + 24, SX + 58, SR]
          rows = [%w[REV DATE DESCRIPTION]] + revs
          rows.each_with_index do |r, i|
            zt = t2 - i * rh
            3.times { |k| txt(@e, r[k], (cols[k] + cols[k + 1]) / 2.0, zt - rh / 2.0 - 1.5, i.zero? ? 2.8 : 3.2, true, :center) }
            sep[zt - rh]
          end
          zb = t2 - rows.size * rh
          [1, 2].each { |k| line(@e, cols[k], t2, cols[k], zb) }
          th = (SR - SX) / 3.0
          [['DRAWN', d[:drawn]], ['CHECKED', d[:checked]], ['APPROVED', d[:approved]]].each_with_index do |(a, b), k|
            cxx = SX + th * (k + 0.5)
            txt(@e, a, cxx, zb - rh / 2.0 - 1.5, 2.8, true, :center)
            txt(@e, b, cxx, zb - rh * 1.5 - 1.5, 3.2, false, :center)
          end
          sep[zb - rh]; sep[zb - 2 * rh]
          [1, 2].each { |k| line(@e, SX + th * k, zb, SX + th * k, zb - 2 * rh) }
        end
        task_at(M) do |b|
          line(@e, SX, b + 95, SR, b + 95); line(@e, mid, b, mid, b + 95)
          c1 = (SX + mid) / 2.0; c2 = (mid + SR) / 2.0
          txt(@e, 'DWG NO.', c1, b + 55, 3.0, true, :center); txt(@e, d[:dwg_no], c1, b + 30, 9.0, false, :center)
          txt(@e, 'SHEET', c2, b + 55, 3.0, true, :center); txt(@e, d[:sheet_no], c2, b + 30, 9.0, false, :center)
        end
      end
    end
  end
end

unless file_loaded?(__FILE__)
  sm = UI.menu('Extensions').add_submenu('Sheet Builder')
  sm.add_item('New Sheet...') { IAMS::SheetBuilder.new_sheet }
  sm.add_item('Reset Fields to Sample Defaults') { IAMS::SheetBuilder.reset }
  puts "Sheet Builder v#{IAMS::SheetBuilder::VERSION} loaded."
  file_loaded(__FILE__)
end
