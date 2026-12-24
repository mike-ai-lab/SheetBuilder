# encoding: UTF-8
# MSHK STD SHEET — HtmlDialog wrapper

module MSHK
  module Panel
    HTML_PATH = File.join(File.dirname(File.dirname(__FILE__)), 'html', 'panel.html').freeze

    @dialog = nil

    def self.open
      if @dialog&.visible?
        @dialog.bring_to_front
        Debug.info 'Dialog brought to front'
        return
      end

      @dialog = UI::HtmlDialog.new(
        dialog_title:    "MSHK STD SHEET  v#{MSHK::VERSION}",
        preferences_key: 'MSHK_STD_SHEET',
        style:           UI::HtmlDialog::STYLE_DIALOG,
        width:           480,
        height:          680,
        min_width:       400,
        min_height:      500,
        resizable:       true
      )

      mtime = File.exist?(HTML_PATH) ? File.mtime(HTML_PATH).to_i : Time.now.to_i
      @dialog.set_url("file:///#{HTML_PATH.gsub('\\', '/')}?v=#{mtime}")

      register_callbacks
      @dialog.show
      Debug.info "Dialog opened (cache bust: #{mtime})"
    end

    def self.close
      @dialog&.close
    end

    def self.send_to_js(action, payload = {})
      return unless @dialog&.visible?
      json = { action: action }.merge(payload).to_json
      @dialog.execute_script("window.mshkReceive(#{json})")
    rescue StandardError => ex
      Debug.exception(ex, 'send_to_js')
    end

    def self.register_callbacks
      @dialog.add_action_callback('call') do |_ctx, action, params|
        Debug.info "JS->RB: #{action}"
        route(action, params || {})
      end
      @dialog.set_on_closed do
        Debug.info 'Dialog closed'
        PlacementTool.deactivate
      end
    end

    def self.route(action, params)
      case action
      when 'ready'
        send_to_js('set_version', version: MSHK::VERSION)
      when 'show_tab'
        send_to_js('show_tab', tab: params['tab'] || params[:tab])
      when 'sheet_open'
        Tools::SheetBuilder.build(params)
      when 'sheet_reset'
        Tools::SheetBuilder.reset
      when 'section_marker_place'
        Tools::SectionMarker.arm(params)
      when 'detail_callout_place'
        Tools::DetailCallout.arm(params)
      when 'material_tag_place'
        Tools::MaterialTag.arm(params)
      when 'level_marker_place'
        Tools::LevelMarker.arm(params)
      when 'line_break_place'
        Tools::LineBreak.arm(params)
      when 'iso_view_run'
        Tools::IsoView.run(params)
      else
        Debug.warn "Unknown action: #{action}"
      end
    rescue StandardError => ex
      Debug.exception(ex, "route(#{action})")
      send_to_js('error', message: ex.message)
    end
  end
end
