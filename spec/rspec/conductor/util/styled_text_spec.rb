# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::StyledText do
  let(:green) { "\e[32m" }
  let(:blue) { "\e[34m" }
  let(:reset) { "\e[0m" }

  def family
    "\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}"
  end

  def skin_tone
    "\u{1F44D}\u{1F3FD}"
  end

  def flag
    "\u{1F1FA}\u{1F1F8}"
  end

  def keycap
    "1\uFE0F\u20E3"
  end

  describe ".parse" do
    it "returns an empty text for nil and empty strings" do
      [nil, ""].each do |value|
        text = described_class.parse(value)

        expect(text).to be_empty
        expect(text.logical_lines).to eq([])
        expect(text.width).to eq(0)
        expect(text.plain).to eq("")
        expect(text.to_s).to eq("")
      end
    end

    it "parses plain text into width-one cells" do
      text = described_class.parse("abc")

      expect(text.logical_lines.length).to eq(1)
      expect(text.logical_lines.first.cells.map(&:raw)).to eq(%w[a b c])
      expect(text.logical_lines.first.cells.map(&:glyph)).to eq(%w[a b c])
      expect(text.logical_lines.first.cells.map(&:width)).to eq([1, 1, 1])
      expect(text.logical_lines.first.trailing).to eq("")
      expect(text.width).to eq(3)
      expect(text.plain).to eq("abc")
      expect(text.to_s).to eq("abc")
    end

    it "attaches escape sequences to the next visible cell" do
      text = described_class.parse(green + "foo" + blue + "bar" + reset)
      cells = text.logical_lines.first.cells

      expect(cells.map(&:raw)).to eq([
        "#{green}f",
        "o",
        "o",
        "#{blue}b",
        "a",
        "r",
      ])
      expect(cells.map(&:glyph)).to eq(%w[f o o b a r])
      expect(text.logical_lines.first.trailing).to eq(reset)
      expect(text.width).to eq(6)
      expect(text.plain).to eq("foobar")
      expect(text.to_s).to eq(green + "foo" + blue + "bar" + reset)
    end

    it "keeps trailing escape sequences that have no following glyph" do
      text = described_class.parse(green + reset)
      line = text.logical_lines.first

      expect(text).not_to be_empty
      expect(line.cells).to eq([])
      expect(line.trailing).to eq(green + reset)
      expect(line.width).to eq(0)
      expect(text.plain).to eq("")
      expect(text.to_s).to eq(green + reset)
    end

    it "splits logical lines on newlines" do
      text = described_class.parse("a\nb")

      expect(text.logical_lines.length).to eq(2)
      expect(text.logical_lines.map(&:plain)).to eq(%w[a b])
      expect(text.plain).to eq("a\nb")
      expect(text.to_s).to eq("a\nb")
    end

    it "drops trailing empty lines but keeps middle and leading ones" do
      expect(described_class.parse("a\n").logical_lines.length).to eq(1)
      expect(described_class.parse("\n")).to be_empty
      expect(described_class.parse("a\n\nb").logical_lines.map(&:plain)).to eq(["a", "", "b"])
      expect(described_class.parse("\na").logical_lines.map(&:plain)).to eq(["", "a"])
    end

    it "treats CRLF as a single newline" do
      text = described_class.parse("a\r\nb")

      expect(text.plain).to eq("a\nb")
      expect(text.logical_lines.length).to eq(2)
    end

    it "strips a lone carriage return" do
      text = described_class.parse("abc\rdef")

      expect(text.plain).to eq("abcdef")
      expect(text.logical_lines.first.cells.map(&:glyph)).to eq(%w[a b c d e f])
    end

    it "keeps pending escapes across a stripped carriage return" do
      text = described_class.parse("\e[31m\rdef")

      expect(text.plain).to eq("def")
      expect(text.logical_lines.first.cells.first.raw).to eq("\e[31md")
    end

    it "expands tabs to the next tab stop" do
      text = described_class.parse("a\tb")
      glyphs = text.logical_lines.first.cells.map(&:glyph)

      expect(text.plain).to eq("a#{(" " * 7)}b")
      expect(glyphs).to eq(["a"] + ([" "] * 7) + ["b"])
      expect(text.width).to eq(9)
    end

    it "drops backspaces and other zero-width control characters" do
      expect(described_class.parse("a\bb").plain).to eq("ab")
      expect(described_class.parse("a\ab").plain).to eq("ab")
      expect(described_class.parse("a\fb").plain).to eq("ab")
    end

    it "converts Unicode line separators to spaces" do
      expect(described_class.parse("a\u2028b").plain).to eq("a b")
      expect(described_class.parse("a\u2029b").plain).to eq("a b")
    end

    it "strips non-SGR escape sequences" do
      text = described_class.parse("a\e]0;title\ab\e[?25lc\e[2Jd")
      expect(text.plain).to eq("abcd")
    end

    it "keeps SGR sequences and drops other CSI sequences" do
      text = described_class.parse("a\e[31mb\e[2Kc\e[0md")

      expect(text.plain).to eq("abcd")
      expect(text.to_s).to eq("a\e[31mbc\e[0md")
    end

    it "counts CJK characters as two columns" do
      text = described_class.parse("\u65E5\u672C\u8A9E")

      expect(text.logical_lines.first.cells.map(&:width)).to eq([2, 2, 2])
      expect(text.width).to eq(6)
    end

    it "groups combining sequences into one cell" do
      text = described_class.parse("e\u0301")

      expect(text.logical_lines.first.cells.length).to eq(1)
      expect(text.logical_lines.first.cells.first.glyph).to eq("e\u0301")
      expect(text.width).to eq(1)
    end

    it "groups emoji sequences into one cell" do
      [family, skin_tone, flag, keycap, "\u2764\uFE0F"].each do |emoji|
        text = described_class.parse(emoji)

        expect(text.logical_lines.first.cells.length).to eq(1)
        expect(text.width).to eq(2)
      end
    end

    it "keeps a Prepend character with the following base" do
      text = described_class.parse("a\u0600b")
      cells = text.logical_lines.first.cells

      expect(cells.map(&:glyph)).to eq(["a", "\u0600b"])
      expect(cells.map(&:width)).to eq([1, 1])
    end

    it "keeps control characters as their own zero-width cells" do
      text = described_class.parse("a\u200Bb")
      cells = text.logical_lines.first.cells

      expect(cells.map(&:glyph)).to eq(["a", "\u200B", "b"])
      expect(cells.map(&:width)).to eq([1, 0, 1])
    end

    it "keeps extensions separate from a preceding control character" do
      text = described_class.parse("a\u200B\u0301b")
      cells = text.logical_lines.first.cells

      expect(cells.map(&:glyph)).to eq(["a", "\u200B", "\u0301", "b"])
      expect(cells.map(&:width)).to eq([1, 0, 0, 1])
    end

    it "keeps Hangul jamo separate after a non-Hangul base" do
      cells = described_class.parse("a\u1161b").logical_lines.first.cells

      expect(cells.map(&:glyph)).to eq(["a", "\u1161", "b"])
    end

    it "treats a color boundary as a cell boundary" do
      text = described_class.parse("e\e[31m\u0301")
      cells = text.logical_lines.first.cells

      expect(cells.map(&:glyph)).to eq(["e", "\u0301"])
    end

    it "scrubs invalid UTF-8" do
      text = described_class.parse("\xFF".b)

      expect(text.plain).to eq("\uFFFD")
      expect(text.plain).to be_valid_encoding
    end

    it "converts other encodings to UTF-8" do
      text = described_class.parse("abc".encode(Encoding::ISO_8859_1))

      expect(text.plain).to eq("abc")
      expect(text.plain.encoding).to eq(Encoding::UTF_8)
    end

    it "returns immutable rows of cells" do
      text = described_class.parse("ab")
      cell = text.logical_lines.first.cells.first

      expect(text.logical_lines).to be_frozen
      expect(cell).to be_frozen
      expect(cell.raw).to be_frozen
      expect(cell.glyph).to be_frozen
    end
  end
end
