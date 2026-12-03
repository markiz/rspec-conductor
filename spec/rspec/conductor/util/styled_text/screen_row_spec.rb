# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::StyledText::ScreenRow do
  let(:cell_class) { RSpec::Conductor::Util::StyledText::Cell }
  let(:a) { cell_class.new("a", "a", 1) }
  let(:b) { cell_class.new("b", "b", 1) }

  it "derives body, plain text, and width from cells and wrappers" do
    row = described_class.new(cells: [a, b], prefix: "\e[31m", suffix: "\e[0m")

    expect(row.width).to eq(2)
    expect(row.plain).to eq("ab")
    expect(row.body).to eq("\e[31mab\e[0m")
    expect(row.to_s).to eq("\e[31mab\e[0m")
    expect(row.empty?).to be false
  end

  it "counts wide cells as two columns" do
    wide = cell_class.new("\u65E5", "\u65E5", 2)
    row = described_class.new(cells: [a, wide])

    expect(row.width).to eq(3)
    expect(row.plain).to eq("a\u65E5")
  end

  it "can be empty" do
    row = described_class.new(cells: [])

    expect(row.width).to eq(0)
    expect(row.plain).to eq("")
    expect(row.body).to eq("")
    expect(row).to be_empty
    expect(row).to be_zero_width
  end

  it "keeps zero-width cells out of the width but in the body" do
    combining = cell_class.new("\u0301", "\u0301", 0)
    row = described_class.new(cells: [combining])

    expect(row.width).to eq(0)
    expect(row.body).to eq("\u0301")
    expect(row).to be_zero_width
    expect(row).not_to be_empty
  end

  it "is immutable and snapshots its wrappers" do
    prefix = +"X"
    suffix = +"Y"
    row = described_class.new(cells: [a], prefix: prefix, suffix: suffix)

    prefix << "changed"
    suffix << "changed"

    expect(row).to be_frozen
    expect(row.cells).to be_frozen
    expect(row.body).to be_frozen
    expect(row.plain).to be_frozen
    expect(row.prefix).to eq("X")
    expect(row.suffix).to eq("Y")
  end
end
