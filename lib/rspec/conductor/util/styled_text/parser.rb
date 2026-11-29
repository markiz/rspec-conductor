# frozen_string_literal: true

require "strscan"

require_relative "cell"
require_relative "display_width"
require_relative "logical_line"

module RSpec
  module Conductor
    module Util
      class StyledText
        class Parser
          TAB_STOP = 8
          LINE_SEPARATORS = ["\u2028", "\u2029"].freeze

          def initialize(string)
            @scanner = StringScanner.new(string)
            @lines = []
            @cells = []
            @pending = +""
          end

          # Returns the parsed LogicalLine objects.
          def parse
            until @scanner.eos?
              if @scanner.peek(1) == "\e"
                consume_escape
              elsif (run = @scanner.scan(/[^\x00-\x1F\x7F\u0080-\u009F]+/))
                run.grapheme_clusters.each { |cluster| add_cell(cluster) }
              else
                consume_control(@scanner.getch)
              end
            end

            finish
            @lines
          end

          private

          def consume_escape
            # ECMA-48 Control Sequence Introducer (aka CSI)
            # colors, resets, clearscreens, cursor movement, etc
            if (sequence = @scanner.scan(/\e\[[0-?]*[ -\/]*[@-~]/))
              @pending << sequence if sequence.end_with?("m")
              return
            end

            # Operating System Command (OSC)
            # manage title, clipboard, shell integration, etc.
            # skipped for now (will support OSC hyperlinks in the future)
            if @scanner.scan(/\e\](?:[^\x07\e]|\e(?!\\))*(?:\x07|\e\\|\z)/m)
              return
            end

            # Device Control String (DCS) - sixel graphics, DECRQSS, tmux passthrough
            # Start of String (SOS) - obscure
            # Privacy Message (PM) - obscure
            # Application Program Command (APC) - Kitty graphics protocol
            # skipped for now
            if @scanner.scan(/\e[PX^_](?:[^\e]|\e(?!\\))*(?:\e\\|\z)/m)
              return
            end

            # Character-set designators
            # skipped
            if @scanner.scan(/\e[()*+\-.\/][0-~]/m)
              return
            end

            # malformed or unknown two-byte escape sequence
            # skipped
            @scanner.getch
            @scanner.getch
          end

          def consume_control(char)
            case char
            when "\n"
              finish_line
            when "\t"
              expand_tab
            else
              # Backspace, carriage return and all other control characters are
              # zero-width and intentionally dropped. Userland controls are
              # stripped before the parser sees them.
              nil
            end
          end

          def expand_tab
            width = @cells.sum(&:width)
            spaces = TAB_STOP - (width % TAB_STOP)

            spaces.times do |index|
              raw = (index.zero? && !@pending.empty?) ? @pending + " " : " "
              @cells << Cell.new(raw, " ", 1)
            end

            @pending = +""
          end

          def add_cell(cluster)
            cluster = " " if LINE_SEPARATORS.include?(cluster)
            raw = @pending.empty? ? cluster : @pending + cluster
            @cells << Cell.new(raw, cluster, DisplayWidth.cluster_width(cluster))
            @pending = +""
          end

          def finish_line
            @lines << LogicalLine.new(@cells, @pending)
            @cells = []
            @pending = +""
          end

          def finish
            if @cells.any? || !@pending.empty?
              @lines << LogicalLine.new(@cells, @pending)
            end

            @lines.pop while @lines.any? && @lines.last.empty?
          end
        end

        private_constant :Parser
      end
    end
  end
end
