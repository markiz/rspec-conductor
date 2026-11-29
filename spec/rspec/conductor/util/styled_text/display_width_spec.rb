# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::StyledText::DisplayWidth do
  FAMILY = "\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}"
  SKIN_TONE = "\u{1F44D}\u{1F3FD}"
  FLAG = "\u{1F1FA}\u{1F1F8}"
  KEYCAP = "1\uFE0F\u20E3"
  HEART = "\u2764"
  HEART_EMOJI = "\u2764\uFE0F"
  CJK = "\u65E5\u672C\u8A9E"
  TAG_FLAG = "\u{1F3F4}\u{E0067}\u{E0062}\u{E0065}\u{E006E}\u{E0067}\u{E007F}"

  describe "#codepoint_width" do
    it "returns 1 for ordinary characters" do
      expect(described_class.codepoint_width("a".ord)).to eq(1)
      expect(described_class.codepoint_width("\u2593".ord)).to eq(1) # ambiguous width
    end

    it "returns 2 for East Asian wide and fullwidth characters" do
      expect(described_class.codepoint_width(0x65E5)).to eq(2)
      expect(described_class.codepoint_width(0xFF21)).to eq(2) # fullwidth A
      expect(described_class.codepoint_width(0xD55C)).to eq(2) # Hangul syllable
    end

    it "returns 0 for combining marks, format characters and Hangul Jamo V/T" do
      expect(described_class.codepoint_width(0x0301)).to eq(0) # combining acute
      expect(described_class.codepoint_width(0x200D)).to eq(0) # ZWJ
      expect(described_class.codepoint_width(0xFE0F)).to eq(0) # VS16
      expect(described_class.codepoint_width(0x1161)).to eq(0) # Hangul Jamo V
    end

    it "returns 0 for control characters" do
      expect(described_class.codepoint_width(0x00)).to eq(0)
      expect(described_class.codepoint_width(0x1B)).to eq(0)
      expect(described_class.codepoint_width(0x7F)).to eq(0)
    end
  end

  describe "#cluster_width" do
    it "counts ASCII as one column" do
      expect(described_class.cluster_width("a")).to eq(1)
    end

    it "fast-paths printable ASCII but not controls" do
      expect(described_class.cluster_width(" ")).to eq(1)
      expect(described_class.cluster_width("~")).to eq(1)
      expect(described_class.cluster_width("\x1F")).to eq(0)
      expect(described_class.cluster_width("\x7F")).to eq(0)
    end

    it "counts East Asian characters as two columns" do
      expect(described_class.cluster_width("\u65E5")).to eq(2)
    end

    it "counts a base plus combining mark as one column" do
      expect(described_class.cluster_width("e\u0301")).to eq(1)
    end

    it "collapses ZWJ emoji sequences to two columns" do
      expect(described_class.cluster_width(FAMILY)).to eq(2)
    end

    it "counts emoji modifier sequences as two columns" do
      expect(described_class.cluster_width(SKIN_TONE)).to eq(2)
      expect(described_class.cluster_width("\u{1F3FB}")).to eq(2)
    end

    it "counts regional indicator pairs as two columns" do
      expect(described_class.cluster_width(FLAG)).to eq(2)
      expect(described_class.cluster_width("\u{1F1FA}")).to eq(1)
    end

    it "counts text presentation and emoji presentation hearts differently" do
      expect(described_class.cluster_width(HEART)).to eq(1)
      expect(described_class.cluster_width(HEART_EMOJI)).to eq(2)
    end

    it "counts keycap sequences as two columns" do
      expect(described_class.cluster_width(KEYCAP)).to eq(2)
    end

    it "counts tag flag sequences as two columns" do
      expect(described_class.cluster_width(TAG_FLAG)).to eq(2)
    end

    it "returns zero for a cluster made only of zero-width characters" do
      expect(described_class.cluster_width("\uFE0F")).to eq(0)
      expect(described_class.cluster_width("\u200D")).to eq(0)
    end
  end

  describe "#string_width" do
    it "sums cluster widths" do
      expect(described_class.string_width("abc")).to eq(3)
      expect(described_class.string_width(CJK)).to eq(6)
      expect(described_class.string_width("e\u0301")).to eq(1)
      expect(described_class.string_width(FAMILY * 2)).to eq(4)
    end
  end
end
