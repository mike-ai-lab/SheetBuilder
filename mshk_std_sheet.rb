# encoding: UTF-8
# MSHK STD SHEET — Entry point
# Drop this file (and the src/ folder) into your SketchUp Plugins directory.

require 'sketchup.rb'
require 'extensions.rb'

module MSHK
  VERSION = '1'.freeze unless defined?(VERSION)

  loader = File.join(File.dirname(__FILE__), 'src', 'loader.rb')
  EXTENSION = SketchupExtension.new('MSHK STD SHEET', loader)
  EXTENSION.description = 'Sheet layout, annotation and drawing tools by MSHK.'
  EXTENSION.version     = VERSION
  EXTENSION.creator     = 'MSHK'
  Sketchup.register_extension(EXTENSION, true)
end
