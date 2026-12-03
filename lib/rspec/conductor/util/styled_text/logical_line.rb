# frozen_string_literal: true

module RSpec
  module Conductor
    module Util
      class StyledText
        # One newline-delimited piece of source content.
        class LogicalLine
          attr_reader :cells, :trailing, :width

          def initialize(cells = [], trailing = "")
            @cells = cells
            @trailing = trailing
            @width = cells.sum(&:width)
          end

          def empty?
            cells.empty? && trailing.empty?
          end

          def plain
            cells.map(&:glyph).join
          end

          def to_s
            cells.map(&:raw).join + trailing
          end
        end
      end
    end
  end
end
