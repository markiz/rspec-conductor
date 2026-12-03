# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::StyledText::UnicodeData do
  describe ".in_ranges?" do
    it "finds code points inside a range set" do
      expect(described_class.in_ranges?(described_class::WIDE_RANGES, 0x65E5)).to be true
      expect(described_class.in_ranges?(described_class::WIDE_RANGES, 0x41)).to be false

      expect(described_class.in_ranges?(described_class::ZERO_WIDTH_RANGES, 0x0301)).to be true
    end

    it "returns false for an empty range set" do
      expect(described_class.in_ranges?([], 0x41)).to be false
    end
  end
end
