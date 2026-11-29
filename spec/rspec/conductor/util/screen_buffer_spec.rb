# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::ScreenBuffer do
  let(:output) { StringIO.new }
  let(:screen_buffer) { described_class.new(output) }

  before do
    allow(output).to receive(:tty?).and_return(true)
    allow(output).to receive(:winsize).and_return([80, 25])
  end

  def screen_rows(*strings)
    strings.flat_map do |string|
      RSpec::Conductor::Util::StyledText::TextLayout.new(string, truncate: false).rows(nil)
    end
  end

  describe "#update" do
    it "accepts the new state and writes the row bodies" do
      screen_buffer.update(screen_rows("hello"))
      expect(output.string).to eq("hello")
    end

    it "allows multi-line updates" do
      screen_buffer.update(screen_rows("hello", "world", "third line"))
      expect(output.string).to eq("hello\nworld\nthird line")
    end

    it "rewrites a changed row from the start and clears the rest" do
      screen_buffer.update(screen_rows("hello"))
      output.rewind
      output.truncate(0)

      screen_buffer.update(screen_rows("help"))

      expect(output.string).to eq("\e[1Ghelp\e[K")
    end

    it "allows changing existing outputs in multi-line" do
      screen_buffer.update(screen_rows("hello", "world", "third line"))
      output.rewind
      output.truncate(0)

      screen_buffer.update(screen_rows("help", "world", "third line"))
      expect(output.string).to eq("\e[2A\e[1Ghelp\e[K")

      output.rewind
      output.truncate(0)
      screen_buffer.update(screen_rows("help", "world", "third line 333"))
      expect(output.string).to eq("\e[2B\e[1Gthird line 333")
    end

    it "positions rows correctly with wide characters" do
      screen_buffer.update(screen_rows("\u65E5\u672C\u8A9E", "abc"))
      output.rewind
      output.truncate(0)

      screen_buffer.update(screen_rows("\u65E5\u672C\u8A9Ex", "abc"))

      expect(output.string).to eq("\e[1A\e[1G\u65E5\u672C\u8A9Ex")
    end

    it "clears rows that disappear" do
      screen_buffer.update(screen_rows("a", "b"))
      output.rewind
      output.truncate(0)

      screen_buffer.update(screen_rows("a"))

      expect(output.string).to eq("\e[1G\e[K")
    end

    it "clears leftover zero-width cells even when the display width is unchanged" do
      screen_buffer.update(screen_rows("a\u200Bb"))
      output.rewind
      output.truncate(0)

      screen_buffer.update(screen_rows("ab"))

      expect(output.string).to include("\e[K")
    end

    it "prints plain text for non-tty output" do
      allow(output).to receive(:tty?).and_return(false)

      screen_buffer.update(screen_rows("\e[32mhello\e[0m"))

      expect(output.string).to eq("hello\n")
    end
  end

  describe "#scroll_to_bottom" do
    it "scrolls down to the last character, creating a new line if needed" do
      screen_buffer.update(screen_rows("hello", "world", "third line"))
      screen_buffer.update(screen_rows("hello 1", "world", "third line"))
      output.rewind
      output.truncate(0)

      screen_buffer.scroll_to_bottom
      expect(output.string).to eq("\e[2B\n")
    end

    it "avoids extending the buffer height when called multiple times" do
      screen_buffer.update(screen_rows("hello world"))
      output.rewind
      output.truncate(0)
      screen_buffer.scroll_to_bottom
      screen_buffer.scroll_to_bottom
      screen_buffer.scroll_to_bottom
      expect(output.string).to eq("\n")
    end
  end
end
