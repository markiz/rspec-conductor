# frozen_string_literal: true

module RSpec
  module Conductor
    module Util
      class StyledText
        # One physical terminal row produced by TextLayout.
        #
        # body = prefix + cells + suffix, where prefix re-establishes the style
        # active at the row start and suffix closes it
        class ScreenRow
          attr_reader :body, :cells, :width, :prefix, :suffix, :plain

          def initialize(cells:, prefix: "", suffix: "")
            @cells = cells.freeze
            @width = cells.sum(&:width)
            @prefix = prefix.dup.freeze
            @suffix = suffix.dup.freeze
            @body = (@prefix + cells.map(&:raw).join + @suffix).freeze
            @plain = cells.map(&:glyph).join.freeze
            freeze
          end

          def to_s
            body
          end

          # A row can have zero display width and still contain bytes (for
          # example, an escape-only row or a lone combining mark).
          def zero_width?
            width.zero?
          end

          def empty?
            body.empty?
          end
        end
      end
    end
  end
end
