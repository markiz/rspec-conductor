# frozen_string_literal: true

module RSpec
  module Conductor
    module Util
      class ScreenBuffer
        include Util::ANSI

        EMPTY_ROW = StyledText::ScreenRow.new(cells: [])

        def initialize(output = $stdout)
          @output = output
          @rows = []
          @cursor_row = 0
          @cursor_col = 0
          @height = 1
        end

        # Accepts new state as an array of StyledText::ScreenRow objects.
        #
        # Rows are emitted whole from column zero. Each row already carries the
        # styles needed to render it standalone, which is simpler and less
        # error-prone than reconstructing SGR state for a partial row update.
        def update(new_rows)
          new_rows = Array(new_rows)

          unless @output.tty?
            @output.puts new_rows.map(&:plain)
            return
          end

          ops = rows_diff(new_rows)
          unless ops.empty?
            @output.print(ops)
            @output.flush
          end
          @rows = new_rows.dup
        end

        def scroll_to_bottom
          @output.print move_cursor(@height, 0, resize_height: false)
        end

        private

        def rows_diff(new_rows)
          buf = +""

          [new_rows.length, @rows.length].max.times do |row|
            old_row = @rows[row] || EMPTY_ROW
            new_row = new_rows[row] || EMPTY_ROW

            next if old_row.body == new_row.body

            buf << move_cursor(row, 0)
            buf << new_row.body
            if old_row.width > new_row.width ||
               old_row.cells.length > new_row.cells.length ||
               (!old_row.empty? && new_row.empty?)
              buf << clear_line_forward
            end

            @cursor_col = new_row.width
          end

          buf
        end

        def move_cursor(row, col, resize_height: true)
          buf = +""

          if row < @cursor_row
            buf << cursor_up(@cursor_row - row)
          elsif row > @cursor_row
            # if our current screen buffer is shorter than the row we want to go to,
            # then we need to output new lines until we reach the right height
            buf << cursor_down([row - @cursor_row, @height - @cursor_row - 1].min)
            newlines = row - @height + 1
            if newlines > 0
              buf << "\n" * newlines
              @cursor_col = 0
            end
          end

          buf << cursor_column(col + 1) if @cursor_col != col
          @height = [@height, row + 1].max if resize_height
          @cursor_row = row
          @cursor_col = col
          buf
        end
      end
    end
  end
end
