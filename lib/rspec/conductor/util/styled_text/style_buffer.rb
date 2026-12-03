# frozen_string_literal: true

module RSpec
  module Conductor
    module Util
      class StyledText
        # Tracks the SGR state of a stream of styled text.
        #
        # The buffer is the concatenation of SGR sequences since the last full
        # reset. Replaying it reproduces the current state, including selective
        # resets such as 39 (default foreground), without having to understand
        # individual SGR attributes.
        class StyleBuffer
          SGR_REGEX = /\e\[[0-9;:]*m/
          RESET = "\e[0m"

          def initialize
            @sgr = +""
          end

          def consume(raw)
            raw.scan(SGR_REGEX) { |code| apply(code) }
            self
          end

          def prefix
            @sgr.dup.freeze
          end

          def active?
            !@sgr.empty?
          end

          private

          def apply(code)
            parts = parameters(code)

            @sgr = +"" if contains_full_reset?(parts)
            @sgr << code if parts.any? { |part| !zero_param?(part) }
          end

          def parameters(code)
            params = code[2..-2]
            params.empty? ? [] : params.split(";", -1)
          end

          def contains_full_reset?(parts)
            return true if parts.empty?

            index = 0
            while index < parts.length
              part = parts[index]

              # ITU T.416 / ISO 8613-6 style for SGR subparameters
              if part.include?(":")
                return true if zero_param?(part.split(":", 2).first)
                index += 1
              # 38 = fg color; 48 = bg color; 58 = underline color
              # if we see one of those, skip the next few parameters encoding the color
              elsif part == "38" || part == "48" || part == "58"
                index += 1
                mode = parts[index]
                index += if mode == "5"
                           2
                         elsif mode == "2"
                           4
                         else
                           1
                         end
              else
                return true if zero_param?(part)
                index += 1
              end
            end

            false
          end

          def zero_param?(part)
            part.empty? || part.match?(/\A0+\z/)
          end
        end
      end
    end
  end
end
