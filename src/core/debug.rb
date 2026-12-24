# encoding: UTF-8
# MSHK STD SHEET — Debug logger
# Keeps last MAX_SESSIONS session blocks in debug.log (same folder as entry point).
# Each session starts with a short timestamp header and ends cleanly.
# Lines beyond MAX_LINES per session are dropped with a warning.

module MSHK
  module Debug
    LOG_PATH     = File.join(File.dirname(File.dirname(File.dirname(__FILE__))), 'debug.log').freeze
    MAX_SESSIONS = 3
    MAX_LINES    = 300  # hard cap per session to keep file readable

    @lines   = []
    @capped  = false
    @session = Time.now.strftime('%d/%m/%Y %H:%M')

    def self.start_session
      @lines  = []
      @capped = false
      log "=== MSHK STD SHEET  session #{@session} ==="
    end

    def self.log(msg)
      return if @capped
      if @lines.size >= MAX_LINES
        @lines << '... [log capped]'
        @capped = true
        flush
        return
      end
      entry = "[#{Time.now.strftime('%H:%M:%S')}] #{msg}"
      @lines << entry
      puts entry   # also echoes to Ruby console
    end

    def self.info(msg);  log("INFO  #{msg}"); end
    def self.warn(msg);  log("WARN  #{msg}"); end
    def self.error(msg); log("ERROR #{msg}"); end

    def self.exception(ex, context = nil)
      error "#{context ? context + ': ' : ''}#{ex.message}"
      ex.backtrace&.first(4)&.each { |l| log "      #{l}" }
      flush
    end

    def self.flush
      begin
        raw      = File.exist?(LOG_PATH) ? File.read(LOG_PATH, encoding: 'UTF-8') : ''
        sessions = raw.split(/(?=^=== MSHK)/).map(&:strip).reject(&:empty?)
        sessions = sessions.last(MAX_SESSIONS - 1)   # keep room for current
        sessions << @lines.join("\n")
        File.write(LOG_PATH, sessions.join("\n\n") + "\n", encoding: 'UTF-8')
      rescue StandardError => ex
        puts "MSHK Debug flush failed: #{ex.message}"
      end
    end

    # Call at session end so final state is written
    def self.close
      log "=== session end ==="
      flush
    end
  end
end
