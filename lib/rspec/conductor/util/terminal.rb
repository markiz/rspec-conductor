# frozen_string_literal: true

module RSpec
  module Conductor
    module Util
      class Terminal
        include Util::ANSI

        class Line
          attr_reader :content, :truncate

          def initialize(terminal, content, truncate: true, redraw: true)
            @terminal = terminal
            @truncate = truncate
            @content = content
            @layout = StyledText::TextLayout.new(content, truncate: truncate)
            yield self if block_given?
            @terminal.redraw if redraw
          end

          def update(new_content, redraw: true)
            @content = new_content
            @layout.replace(new_content)

            @terminal.redraw if redraw
          end

          def rows(width)
            @layout.rows(width)
          end

          def to_s
            @content
          end

          def lines
            @content ? [self] : []
          end
        end

        class Box
          def initialize(terminal)
            @terminal = terminal
            @contents = []
            yield self if block_given?
          end

          def line(content = "", truncate: true, redraw: true)
            Line.new(@terminal, content, truncate: truncate, redraw: redraw) { |l| @contents << l }
          end

          def puts(content = "", redraw: true)
            line(content, truncate: false, redraw: redraw)
          end

          def box
            Box.new(@terminal) { |b| @contents << b }
          end

          def lines
            @contents.flat_map(&:lines)
          end
        end

        def initialize(output = $stdout, screen_buffer = ScreenBuffer.new(output))
          @output = output
          @screen_buffer = screen_buffer
          @wrapper_box = Box.new(self)
        end

        def line(content = "", **kwargs)
          @wrapper_box.line(content, **kwargs)
        end

        def puts(content = "", **kwargs)
          @wrapper_box.puts(content, **kwargs)
        end

        def box
          @wrapper_box.box
        end

        def scroll_to_bottom
          @screen_buffer.scroll_to_bottom
        end

        def redraw
          width = tty? ? tty_width(@output) : nil
          rows = @wrapper_box.lines.flat_map { |line| line.rows(width) }
          @screen_buffer.update(rows.take(tty_height(@output) - 1))
        end

        private

        def tty?
          @output.tty?
        end
      end
    end
  end
end
