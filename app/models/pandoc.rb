require "open3"

# Runs Pandoc, which converts Word files and Scrivener's scenes to HTML. Nothing is written to disk: the file goes
# in through a pipe, and the HTML comes out of one.
module Pandoc
  class Error < StandardError
    attr_reader :reason

    def initialize(reason)
      @reason = reason
      super("Pandoc failed: #{reason}")
    end
  end

  TIME_LIMIT = 3.minutes
  MEMORY_LIMIT = "512M"
  OUT_OF_MEMORY = 251

  # The sandbox stops a document from pulling in other files or web pages.
  COMMAND = [ "pandoc", "--sandbox", "--to=html", "--wrap=none", "+RTS", "-M#{MEMORY_LIMIT}", "-RTS" ]

  def self.to_html(document, from:)
    # Pandoc's own error messages can quote the manuscript, so they're thrown away, not logged.
    Open3.popen2(*COMMAND, "--from=#{from}", err: File::NULL) do |input, output, process|
      html = Timeout.timeout(TIME_LIMIT) do
        # Written from a thread, so neither side can end up waiting for the other.
        Thread.new { write(document, input) }
        output.set_encoding(Encoding::UTF_8).read
      end

      raise Error.new(reason_for(process.value)) unless process.value.success?
      html
    rescue Timeout::Error
      Process.kill(:KILL, process.pid)
      raise Error.new("too_long")
    end
  end

  def self.write(document, input)
    input.binmode
    input.write(document)
    input.close
  rescue Errno::EPIPE, IOError
    # Pandoc stopped, or was stopped, before reading everything. to_html works out why.
  end

  # If the server itself runs out of memory, it kills Pandoc, which then has no exit status.
  def self.reason_for(status)
    status.signaled? || status.exitstatus == OUT_OF_MEMORY ? "too_big" : "unreadable"
  end

  private_class_method :write, :reason_for
end
