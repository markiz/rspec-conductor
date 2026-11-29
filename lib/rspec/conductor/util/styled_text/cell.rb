# frozen_string_literal: true

module RSpec
  module Conductor
    module Util
      class StyledText
        # One grapheme and the bytes needed to emit it.
        #
        # raw   - exact bytes, including leading zero-width escape sequences
        # glyph - the visible grapheme, without escapes
        # width - terminal columns: 0, 1 or 2
        Cell = Struct.new(:raw, :glyph, :width) do
          def initialize(raw, glyph, width)
            super(raw.freeze, glyph.freeze, width)
            freeze
          end

          def zero?
            width.zero?
          end

          def wide?
            width == 2
          end

          def whitespace?
            raw == glyph && glyph.match?(/\A[[:space:]]+\z/)
          end

          def to_s
            raw
          end
        end
      end
    end
  end
end
