# frozen_string_literal: true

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
