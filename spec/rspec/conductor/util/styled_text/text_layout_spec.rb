# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::StyledText::TextLayout do
  let(:green) { "\e[32m" }
  let(:blue) { "\e[34m" }
  let(:reset) { "\e[0m" }
  let(:dot) { green + "." + reset }

  def family
    "\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}"
  end

  def layout(content, truncate: false)
    described_class.new(content, truncate: truncate)
  end

  describe "wrapping" do
    it "splits cells by display width" do
      rows = layout(dot * 10).rows(5)

      expect(rows.length).to eq(2)
      expect(rows.map(&:width)).to eq([5, 5])
      expect(rows.map(&:plain)).to eq([".....", "....."])
      expect(rows.map(&:suffix)).to eq([reset, reset])
    end

    it "keeps the logical line on one row when it fits" do
      rows = layout(dot * 10).rows(10)

      expect(rows.length).to eq(1)
      expect(rows.first.width).to eq(10)
      expect(rows.first.plain).to eq("..........")
    end

    it "re-establishes the style active at the row start" do
      rows = layout(green + "abcdef").rows(3)

      expect(rows.map(&:plain)).to eq(%w[abc def])
      expect(rows[0].prefix).to eq("")
      expect(rows[1].prefix).to eq(green)
    end

    it "tracks a color change in the middle of a line" do
      rows = layout(green + "ab" + blue + "cd").rows(10)

      expect(rows.length).to eq(1)
      expect(rows.first.plain).to eq("abcd")
      expect(rows.first.body).to eq(green + "ab" + blue + "cd" + reset)
    end

    it "splits the GfooBbarR example at width four" do
      rows = layout(green + "foo" + blue + "bar" + reset).rows(4)

      expect(rows.map(&:plain)).to eq(%w[foob ar])
      expect(rows[0].body).to eq("#{green}foo#{blue}b#{reset}")
      expect(rows[1].prefix).to eq("#{green}#{blue}")
      expect(rows[1].body).to eq("#{green}#{blue}ar#{reset}")
    end

    it "counts CJK characters as two columns" do
      rows = layout("\u65E5\u672C\u8A9E").rows(4)

      expect(rows.map(&:width)).to eq([4, 2])
      expect(rows.map(&:plain)).to eq(["\u65E5\u672C", "\u8A9E"])
    end

    it "does not split a wide character at the boundary" do
      rows = layout("\u65E5\u672C\u8A9E").rows(3)

      expect(rows.map(&:width)).to eq([2, 2, 2])
      expect(rows.map(&:plain)).to eq(["\u65E5", "\u672C", "\u8A9E"])
    end

    it "keeps an emoji sequence as one cell" do
      rows = layout(family).rows(2)

      expect(rows.length).to eq(1)
      expect(rows.first.width).to eq(2)
      expect(rows.first.plain).to eq(family)
    end

    it "keeps zero-width control cells without adding width" do
      rows = layout("a\u200Bb").rows(10)

      expect(rows.length).to eq(1)
      expect(rows.first.width).to eq(2)
      expect(rows.first.plain).to eq("a\u200Bb")
      expect(rows.first.cells.length).to eq(3)
    end

    it "does not let a Prepend character merge into the preceding glyph" do
      rows = layout("a\u0600b").rows(1)

      expect(rows.map(&:plain)).to eq(["a", "\u0600b"])
    end

    it "preserves indentation on every wrapped row" do
      rows = layout("  abcdef").rows(6)

      expect(rows.map(&:width)).to eq([6, 4])
      expect(rows.map(&:plain)).to eq(["  abcd", "  ef"])
    end

    it "reuses the original indentation cells on wrapped rows" do
      rows = layout("\u00A0abcdef").rows(6)

      expect(rows.map(&:plain)).to eq(["\u00A0abcde", "\u00A0f"])
      expect(rows.map(&:width)).to eq([6, 2])
    end

    it "preserves a wide indentation character on wrapped rows" do
      rows = layout("\u3000abcdef").rows(6)

      expect(rows.map(&:plain)).to eq(["\u3000abcd", "\u3000ef"])
      expect(rows.map(&:width)).to eq([6, 4])
    end

    it "handles multiple logical lines" do
      rows = layout("a\nb").rows(10)

      expect(rows.map(&:plain)).to eq(%w[a b])
    end

    it "skips empty logical lines" do
      rows = layout("a\n\nb").rows(10)

      expect(rows.map(&:plain)).to eq(%w[a b])
    end

    it "drops a trailing newline" do
      rows = layout("a\n").rows(10)

      expect(rows.map(&:plain)).to eq(%w[a])
    end

    it "carries an open style across logical lines" do
      rows = layout(green + "foo\nbar" + reset).rows(10)

      expect(rows.map(&:plain)).to eq(%w[foo bar])
      expect(rows[0].prefix).to eq("")
      expect(rows[0].suffix).to eq(reset)
      expect(rows[1].prefix).to eq(green)
      expect(rows[1].suffix).to eq(reset)
    end

    it "does not carry a style that was reset at the end of a logical line" do
      rows = layout(green + "foo" + reset + "\nbar").rows(10)

      expect(rows[0].suffix).to eq(reset)
      expect(rows[1].prefix).to eq("")
      expect(rows[1].suffix).to eq("")
    end

    it "tracks style through indentation" do
      rows = layout("  " + green + "abcdef").rows(4)

      expect(rows.map(&:plain)).to eq(["  ab", "  cd", "  ef"])
      expect(rows.map(&:prefix)).to eq(["", green, green])
      expect(rows.all? { |row| row.body.include?(green) }).to be true
    end

    it "does not treat whitespace that carries escapes as indentation" do
      rows = layout(green + "  " + reset).rows(10)

      expect(rows.map(&:plain)).to eq(["  "])
      expect(rows.first.body).to eq(green + "  " + reset)
    end

    it "returns no rows for empty content" do
      expect(layout("").rows(10)).to eq([])
    end

    it "renders a line that only contains escapes as a zero-width row" do
      rows = layout(green).rows(10)

      expect(rows.length).to eq(1)
      expect(rows.first.width).to eq(0)
      expect(rows.first.plain).to eq("")
      expect(rows.first.suffix).to eq(green + reset)
    end

    it "keeps an all-whitespace line without escapes" do
      rows = layout("a\n   \nb").rows(10)

      expect(rows.map(&:plain)).to eq(["a", "   ", "b"])
    end

    it "keeps an all-whitespace line that carries trailing escapes" do
      rows = layout("a\n  " + reset + "\nb").rows(10)

      expect(rows.map(&:plain)).to eq(["a", "  ", "b"])
      expect(rows[1].width).to eq(2)
      expect(rows[1].suffix).to eq(reset)
    end

    it "does not constrain width when width is nil" do
      rows = layout("abc" * 20).rows(nil)

      expect(rows.length).to eq(1)
      expect(rows.first.width).to eq(60)
    end

    it "honors a row limit" do
      rows = layout(dot * 10).rows(5, limit: 1)

      expect(rows.length).to eq(1)
      expect(rows.first.plain).to eq(".....")
    end

    it "returns no rows for a non-positive width" do
      expect(layout("abc").rows(0)).to eq([])
    end
  end

  describe "truncation" do
    it "keeps the first cells and closes the style" do
      rows = layout(dot * 10, truncate: true).rows(5)

      expect(rows.length).to eq(1)
      expect(rows.first.width).to eq(5)
      expect(rows.first.plain).to eq(".....")
      expect(rows.first.suffix).to eq(reset)
    end

    it "includes the source trailing escapes when the whole line fits" do
      rows = layout(dot * 10, truncate: true).rows(10)

      expect(rows.first.width).to eq(10)
      expect(rows.first.suffix).to eq(reset)
    end

    it "returns one empty row for empty content" do
      rows = layout("", truncate: true).rows(5)

      expect(rows.length).to eq(1)
      expect(rows.first.width).to eq(0)
      expect(rows.first.body).to eq("")
    end

    it "does not truncate when width is nil" do
      rows = layout(green + "foo" + reset, truncate: true).rows(nil)

      expect(rows.first.width).to eq(3)
      expect(rows.first.plain).to eq("foo")
    end

    it "only renders the first logical line" do
      rows = layout("abcdef\nghijkl", truncate: true).rows(3)

      expect(rows.length).to eq(1)
      expect(rows.first.plain).to eq("abc")
    end
  end

  describe "#replace" do
    it "replaces the content" do
      text_layout = layout("a")
      text_layout.replace("b")

      expect(text_layout.rows(10).map(&:plain)).to eq(["b"])
    end
  end

  describe "row caching" do
    it "returns the same frozen rows for the same width and limit" do
      text_layout = layout("abc")
      rows = text_layout.rows(10)

      expect(text_layout.rows(10)).to be(rows)
      expect(text_layout.rows(10, limit: 1)).not_to be(rows)
      expect(rows).to be_frozen
    end

    it "recomputes rows when the width changes" do
      text_layout = layout("abcdef")

      expect(text_layout.rows(6).map(&:plain)).to eq(["abcdef"])
      expect(text_layout.rows(3).map(&:plain)).to eq(%w[abc def])
    end

    it "invalidates cached rows when the content is replaced" do
      text_layout = layout("abc")
      first = text_layout.rows(10)

      text_layout.replace("abcd")

      expect(text_layout.rows(10)).not_to be(first)
      expect(text_layout.rows(10).map(&:plain)).to eq(["abcd"])
    end
  end
end
