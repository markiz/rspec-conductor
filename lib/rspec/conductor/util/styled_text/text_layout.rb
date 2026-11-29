# frozen_string_literal: true

module RSpec
  module Conductor
    module Util
      class StyledText
        # Turns StyledText into terminal rows at a given display width.
        class TextLayout
          RESET = "\e[0m"
          EMPTY_ROWS = [].freeze

          attr_reader :text, :truncate

          def initialize(text, truncate:)
            @truncate = truncate
            replace(text)
          end

          def replace(content)
            @text = content.is_a?(StyledText) ? content : StyledText.parse(content)
            @rows = {}

            self
          end

          # width nil means "do not constrain" (used for non-TTY output).
          #
          # Rows are memoized until the content is replaced. Terminal lines are
          # redrawn on every frame, but only a few of them change, so this keeps
          # unchanged lines from being laid out over and over.
          def rows(width, limit: nil)
            return EMPTY_ROWS if width && width <= 0

            @rows[[width, limit]] ||= begin
              result = truncate ? truncated_rows(width) : wrapped_rows(width, limit)
              result = result.first(limit) if limit
              result.freeze
            end
          end

          private

          def truncated_rows(width)
            # Truncate mode is for single-line status rows; only the first
            # logical line is considered.
            max_width = width || Float::INFINITY
            line = text.logical_lines.first
            cells = line ? line.cells : []
            trailing = line ? line.trailing : ""

            kept = []
            used = 0
            style = StyleBuffer.new

            cells.each do |cell|
              break if used + cell.width > max_width

              kept << cell
              used += cell.width
              style.consume(cell.raw)
            end

            suffix = +""
            if kept.length == cells.length && !trailing.empty?
              suffix << trailing
              style.consume(trailing)
            end
            suffix << RESET if style.active?

            [ScreenRow.new(cells: kept, prefix: "", suffix: suffix)]
          end

          def wrapped_rows(width, limit)
            max_width = width || Float::INFINITY
            result = []
            style = StyleBuffer.new

            text.logical_lines.each do |line|
              break if limit && result.length >= limit
              next if line.empty?

              indent_cells = line.cells.take_while(&:whitespace?)
              body_cells = line.cells.drop(indent_cells.length)
              indent_width = indent_cells.sum(&:width)
              available = [max_width - indent_width, 1].max

              first_prefix = style.prefix
              indent_cells.each { |cell| style.consume(cell.raw) }

              slices = slice_cells(body_cells, available)
              slices.each_with_index do |slice, index|
                break if limit && result.length >= limit

                prefix = index.zero? ? first_prefix : style.prefix
                slice.each { |cell| style.consume(cell.raw) }

                suffix = +""
                if index == slices.length - 1 && !line.trailing.empty?
                  suffix << line.trailing
                  style.consume(line.trailing)
                end
                suffix << RESET if style.active?

                row_cells = indent_cells + slice
                result << ScreenRow.new(cells: row_cells, prefix: prefix, suffix: suffix)
              end
            end

            result
          end

          def slice_cells(cells, available)
            slices = []
            current = []
            used = 0

            cells.each do |cell|
              if !current.empty? && used + cell.width > available
                slices << current
                current = []
                used = 0
              end

              current << cell
              used += cell.width
            end

            slices << current unless current.empty?
            slices << [] if slices.empty?
            slices
          end
        end
      end
    end
  end
end
