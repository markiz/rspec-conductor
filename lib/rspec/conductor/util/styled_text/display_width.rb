# frozen_string_literal: true

require_relative "unicode_data"

module RSpec
  module Conductor
    module Util
      class StyledText
        # Terminal display width for grapheme clusters.
        #
        # Widths are 0, 1 or 2 columns:
        #   0 - combining marks, format characters, Hangul Jamo V/T
        #   1 - ordinary narrow characters (the default)
        #   2 - East Asian Wide/Fullwidth characters and emoji presentation
        module DisplayWidth
          module_function

          ZWJ = 0x200D
          VS16 = 0xFE0F
          KEYCAP = 0x20E3
          EMOJI_MODIFIERS = (0x1F3FB..0x1F3FF)
          REGIONAL_INDICATORS = (0x1F1E6..0x1F1FF)

          def cluster_width(cluster)
            return 1 if cluster.bytesize == 1 && ascii?(cluster.getbyte(0)) # hot path optimization

            codepoints = cluster.codepoints
            return 0 if codepoints.empty?

            widths = codepoints.map { |codepoint| codepoint_width(codepoint) }
            return 0 if widths.all?(&:zero?)

            return 2 if codepoints.include?(VS16)
            return 2 if codepoints.include?(KEYCAP)
            return 2 if codepoints.any? { |codepoint| EMOJI_MODIFIERS.cover?(codepoint) }
            return 2 if codepoints.include?(ZWJ) && widths.any? { |width| width == 2 }

            widths.sum
          end

          def codepoint_width(codepoint)
            return 1 if ascii?(codepoint)
            return 0 if control?(codepoint)
            return 0 if zero?(codepoint)
            return 2 if wide?(codepoint)

            1
          end

          # Width of plain text (no escape sequences).
          def string_width(string)
            string.grapheme_clusters.sum { |cluster| cluster_width(cluster) }
          end

          def ascii?(codepoint)
            0x20 <= codepoint && codepoint <= 0x7E
          end

          def wide?(codepoint)
            UnicodeData.in_ranges?(UnicodeData::WIDE_RANGES, codepoint)
          end

          def zero?(codepoint)
            UnicodeData.in_ranges?(UnicodeData::ZERO_WIDTH_RANGES, codepoint)
          end

          def control?(codepoint)
            codepoint < 0x20 || (codepoint >= 0x7F && codepoint <= 0x9F)
          end
        end
      end
    end
  end
end
