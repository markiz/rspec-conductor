# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::ANSI do
  describe "#colorize" do
    it "allows using a single color" do
      expect(described_class.colorize("hello", :red))
        .to eq("\e[31mhello\e[0m")
    end

    it "allows using multiple colors" do
      expect(described_class.colorize("hello", [:bold, :red]))
        .to eq("\e[1;31mhello\e[0m")
    end

    it "allows setting reset to false" do
      expect(described_class.colorize("hello", :red, reset: false))
        .to eq("\e[31mhello")
    end

    describe "#color_code" do
      it "returns ansi color code" do
        expect(described_class.color_code(:red)).to eq("31")
        expect(described_class.color_code(:red)).to eq("31")
      end
    end

    describe "#cursor_up" do
      it "returns ansi code for lines up" do
        expect(described_class.cursor_up(1)).to eq("\e[1A")
        expect(described_class.cursor_up(7)).to eq("\e[7A")
        expect(described_class.cursor_up(13)).to eq("\e[13A")
      end

      it "returns empty string for non-positive numbers" do
        expect(described_class.cursor_up(-1)).to eq("")
      end
    end

    describe "#cursor_down" do
      it "returns ansi code for lines down" do
        expect(described_class.cursor_down(1)).to eq("\e[1B")
        expect(described_class.cursor_down(7)).to eq("\e[7B")
        expect(described_class.cursor_down(13)).to eq("\e[13B")
      end

      it "returns empty string for non-positive numbers" do
        expect(described_class.cursor_down(-1)).to eq("")
      end
    end

    describe "#clear_line" do
      it "returns a code for ansi line clear" do
        expect(described_class.clear_line).to eq("\e[2K\r")
      end
    end

    describe "#visible_chars" do
      it "strips all ansi codes" do
        # <cursor up 2 lines><bold, red>hello<reset> => hello
        expect(described_class.visible_chars("\e[2A\e[1;31mhello\e[0m")).to eq("hello")
      end

      it "strips OSC and control sequences too" do
        expect(described_class.visible_chars("a\e]0;title\ab")).to eq("ab")
      end
    end

    describe "#sanitize" do
      it "strips SGR, CSI, OSC, DCS and character-set escapes" do
        expect(described_class.sanitize("\e[31mred\e[0m")).to eq("red")
        expect(described_class.sanitize("a\e[?25lb")).to eq("ab")
        expect(described_class.sanitize("a\e]0;title\ab")).to eq("ab")
        expect(described_class.sanitize("a\e]8;;https://example.com\e\\link\e]8;;\e\\")).to eq("alink")
        expect(described_class.sanitize("a\eP1;2qpayload\e\\b")).to eq("ab")
        expect(described_class.sanitize("a\e(Bb")).to eq("ab")
      end

      it "keeps newlines and tabs but drops other controls" do
        expect(described_class.sanitize("a\nb\tc\rd\ae")).to eq("a\nb\tcde")
      end
    end

    describe "#tty_width" do
      it "returns some number" do
        expect(described_class.tty_width).to be > 0
      end
    end
  end
end
