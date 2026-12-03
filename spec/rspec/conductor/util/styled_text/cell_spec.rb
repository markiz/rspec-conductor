# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::StyledText::Cell do
  def cell(raw, glyph = raw, width = 1)
    described_class.new(raw, glyph, width)
  end

  describe "#whitespace?" do
    it "is true for unstyled whitespace" do
      expect(cell(" ")).to be_whitespace
      expect(cell("\t")).to be_whitespace
      expect(cell("\u00A0")).to be_whitespace
    end

    it "is false for styled whitespace" do
      expect(cell("\e[31m ", " ")).not_to be_whitespace
    end

    it "is false for non-whitespace" do
      expect(cell("a")).not_to be_whitespace
    end

    it "is false for a zero-width control cell" do
      expect(cell("\u200B", "\u200B", 0)).not_to be_whitespace
    end
  end
end
