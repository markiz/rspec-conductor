# frozen_string_literal: true

require_relative "string_utils"

module RSpec
  module Conductor
    module Util
      # Parsed, styled text: a sequence of logical lines, each a sequence of
      # grapheme cells plus any trailing escape sequences.
      class StyledText
        attr_reader :logical_lines

        class << self
          def parse(string)
            string = StringUtils.convert_to_safe_utf8(string.to_s)
            return new([]) if string.empty?

            new(Parser.new(string).parse)
          end
        end

        def initialize(logical_lines)
          @logical_lines = logical_lines.freeze
        end

        def empty?
          logical_lines.empty?
        end

        def width
          logical_lines.sum(&:width)
        end

        def plain
          logical_lines.map(&:plain).join("\n")
        end

        def to_s
          logical_lines.map(&:to_s).join("\n")
        end
      end
    end
  end
end

require_relative "styled_text/unicode_data"
require_relative "styled_text/display_width"
require_relative "styled_text/cell"
require_relative "styled_text/logical_line"
require_relative "styled_text/parser"
require_relative "styled_text/style_buffer"
require_relative "styled_text/screen_row"
require_relative "styled_text/text_layout"
