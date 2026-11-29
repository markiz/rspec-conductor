# frozen_string_literal: true

require "spec_helper"

class TerminalRecordingScreenBuffer
  attr_reader :updates, :scroll_count

  def initialize
    @updates = []
    @scroll_count = 0
  end

  def update(rows)
    @updates << rows.map(&:body)
  end

  def scroll_to_bottom
    @scroll_count += 1
  end
end

describe RSpec::Conductor::Util::Terminal do
  let(:output) { StringIO.new }
  let(:tty) { true }
  let(:tty_width) { 80 }
  let(:tty_height) { 25 }
  let(:screen_buffer) { TerminalRecordingScreenBuffer.new }
  let(:terminal) { described_class.new(output, screen_buffer) }

  before do
    allow(output).to receive(:tty?).and_return(tty)
    allow(output).to receive(:winsize).and_return([tty_height, tty_width])
  end

  def last_rows
    screen_buffer.updates.last
  end

  describe "#puts" do
    it "creates a non-truncatable line" do
      line = terminal.puts "hello world"
      expect(line.truncate).to be false
    end

    it "writes content to the screen buffer" do
      terminal.puts "hello"
      expect(last_rows).to eq(["hello"])

      terminal.puts "world"
      expect(last_rows).to eq(["hello", "world"])
    end

    it "allows updating a line" do
      line = terminal.puts "hello"
      expect(last_rows).to eq(["hello"])

      line.update("hello world")
      expect(last_rows).to eq(["hello world"])
    end

    it "translates longer lines into multiple screen lines for the buffer" do
      terminal.puts "A" * tty_width
      expect(last_rows).to eq(["A" * tty_width])

      terminal.puts "B" * (tty_width + 1)
      expect(last_rows).to eq(["A" * tty_width, "B" * tty_width, "B"])
    end
  end

  describe "#line" do
    it "creates a truncatable line" do
      line = terminal.line "hello world"
      expect(line.truncate).to be true
    end

    it "writes content to the screen buffer" do
      terminal.line "hello"
      expect(last_rows).to eq(["hello"])

      terminal.line "world"
      expect(last_rows).to eq(["hello", "world"])
    end

    it "allows updating a line" do
      line = terminal.line "hello"
      expect(last_rows).to eq(["hello"])

      line.update("hello world")
      expect(last_rows).to eq(["hello world"])
    end

    it "truncates longer lines" do
      terminal.line "A" * tty_width
      expect(last_rows).to eq(["A" * tty_width])

      terminal.line "B" * (tty_width + 1)
      expect(last_rows).to eq(["A" * tty_width, "B" * tty_width])
    end

    it "supports the no-redraw option" do
      terminal.line "A", redraw: false
      terminal.line "B", redraw: false

      expect(screen_buffer.updates).to be_empty

      terminal.redraw
      expect(last_rows).to eq(["A", "B"])
    end
  end

  describe "layout" do
    it "truncates by display width rather than character count" do
      allow(terminal).to receive(:tty_width).and_return(4)

      terminal.line("\u65E5\u672C\u8A9Eabc")

      expect(last_rows).to eq(["\u65E5\u672C"])
    end

    it "closes an active style when truncating" do
      allow(terminal).to receive(:tty_width).and_return(3)

      terminal.line("\e[32mabc\e[0mdef")

      expect(last_rows).to eq(["\e[32mabc\e[0m"])
    end

    it "wraps styled content and re-establishes the style on every row" do
      allow(terminal).to receive(:tty_width).and_return(3)

      terminal.puts("\e[32mabcdef\e[0m")

      expect(last_rows).to eq([
        "\e[32mabc\e[0m",
        "\e[32mdef\e[0m",
      ])
    end

    it "wraps wide characters without splitting cells" do
      allow(terminal).to receive(:tty_width).and_return(4)

      terminal.puts("\u65E5\u672C\u8A9E")

      expect(last_rows).to eq(["\u65E5\u672C", "\u8A9E"])
    end

    it "preserves indentation on wrapped rows" do
      allow(terminal).to receive(:tty_width).and_return(6)

      terminal.puts("  abcdef")

      expect(last_rows).to eq(["  abcd", "  ef"])
    end

    it "does not constrain width for non-tty output" do
      allow(output).to receive(:tty?).and_return(false)

      terminal.puts("abcdef")

      expect(last_rows).to eq(["abcdef"])
    end

    it "clips rows to the terminal height minus one" do
      allow(output).to receive(:winsize).and_return([10, tty_width])

      12.times { |i| terminal.puts("line #{i}") }

      expect(last_rows.length).to eq(9)
    end
  end

  describe "Line" do
    it "re-lays out when the same string object is mutated in place" do
      content = +"a"
      line = terminal.line(content)

      content << "b"
      line.update(content, redraw: false)

      expect(line.rows(10).map(&:plain)).to eq(["ab"])
    end

    it "keeps only the last max_rows rows of a wrapped line" do
      allow(terminal).to receive(:tty_width).and_return(3)
      line = terminal.line("abcdefghij", truncate: false, max_rows: 2)

      expect(line.max_rows).to eq(2)
      expect(line.rows(3).map(&:plain)).to eq(["ghi", "j"])
    end

    it "supports max_rows through puts" do
      allow(terminal).to receive(:tty_width).and_return(3)
      terminal.puts("abcdefghij", max_rows: 2)

      expect(last_rows).to eq(["ghi", "j"])
    end
  end

  describe "#box" do
    it "supports a box with lines" do
      box1 = terminal.box
      box1.line "box1 line1"
      box2 = terminal.box
      box2.line "box2 line1"
      box1.line "box1 line2"
      box2.line "box2 line2"

      expect(last_rows).to eq(["box1 line1", "box1 line2", "box2 line1", "box2 line2"])
    end
  end

  describe "#redraw" do
    it "calls screen_buffer#update" do
      terminal.redraw
      expect(screen_buffer.updates.last).to eq([])
    end
  end

  describe "#scroll_to_bottom" do
    it "calls screen_buffer#scroll_to_bottom" do
      expect { terminal.scroll_to_bottom }.to change { screen_buffer.scroll_count }.by(1)
    end
  end
end
