# encoding: UTF-8
# MSHK STD SHEET — Loader

module MSHK
  VERSION = '1'.freeze                                  unless defined?(VERSION)
  ROOT    = File.dirname(File.dirname(__FILE__)).freeze unless defined?(ROOT)
  SRC     = File.dirname(__FILE__).freeze               unless defined?(SRC)

  # Use `load` (not `require`) for all extension files so SketchUp always
  # runs the latest version from disk — no stale cache between reloads.
  load File.join(SRC, 'core', 'debug.rb')
  Debug.start_session

  load File.join(SRC, 'core', 'helpers.rb')
  load File.join(SRC, 'core', 'placement.rb')
  load File.join(SRC, 'ui',   'dialog.rb')

  module Tools; end
  load File.join(SRC, 'tools', 'sheet_builder.rb')
  load File.join(SRC, 'tools', 'section_marker.rb')
  load File.join(SRC, 'tools', 'detail_callout.rb')
  load File.join(SRC, 'tools', 'material_tag.rb')
  load File.join(SRC, 'tools', 'level_marker.rb')
  load File.join(SRC, 'tools', 'line_break.rb')
  load File.join(SRC, 'tools', 'iso_view.rb')

  Debug.info "MSHK STD SHEET v#{VERSION} loaded"

  unless file_loaded?(__FILE__)

    # ---- Menu ----
    ext_menu = UI.menu('Extensions').add_submenu('MSHK STD SHEET')
    ext_menu.add_item('Open Panel')      { MSHK::Panel.open }
    ext_menu.add_separator
    ext_menu.add_item('Sheet Builder...') { MSHK::Panel.open; MSHK::Panel.send_to_js('show_tab', tab: 'sheet') }
    ext_menu.add_separator
    ann = ext_menu.add_submenu('Annotations')
    ann.add_item('Section Marker') { MSHK::Panel.open; MSHK::Panel.send_to_js('show_tab', tab: 'section') }
    ann.add_item('Detail Callout') { MSHK::Panel.open; MSHK::Panel.send_to_js('show_tab', tab: 'callout') }
    ann.add_item('Material Tag')   { MSHK::Panel.open; MSHK::Panel.send_to_js('show_tab', tab: 'tag') }
    ann.add_item('Level Marker')   { MSHK::Panel.open; MSHK::Panel.send_to_js('show_tab', tab: 'level') }
    ann.add_item('Break Line')     { MSHK::Panel.open; MSHK::Panel.send_to_js('show_tab', tab: 'break') }
    ext_menu.add_separator
    ext_menu.add_item('Make ISO View') { MSHK::Panel.open; MSHK::Panel.send_to_js('show_tab', tab: 'iso') }

    # ---- Toolbar ----
    tb        = UI::Toolbar.new('MSHK STD SHEET')
    btn_panel = UI::Command.new('MSHK Panel') { MSHK::Panel.open }
    btn_panel.tooltip         = 'MSHK STD SHEET - Open Panel'
    btn_panel.status_bar_text = 'Open the MSHK drawing tools panel'
    icon = File.join(ROOT, 'icons', 'mshk_panel')
    btn_panel.small_icon = "#{icon}.png" if File.exist?("#{icon}.png")
    btn_panel.large_icon = "#{icon}.png" if File.exist?("#{icon}.png")
    tb.add_item(btn_panel)
    tb.restore

    file_loaded(__FILE__)
    puts "MSHK STD SHEET v#{VERSION} ready."
  end

end
