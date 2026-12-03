# frozen_string_literal: true

require "spec_helper"

describe RSpec::Conductor::Util::StyledText::StyleBuffer do
  let(:buffer) { described_class.new }

  it "starts inactive" do
    expect(buffer.prefix).to eq("")
    expect(buffer.active?).to be false
  end

  it "tracks a color" do
    buffer.consume("\e[31m")

    expect(buffer.prefix).to eq("\e[31m")
    expect(buffer.active?).to be true
  end

  it "clears on a full reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[0m")

    expect(buffer.prefix).to eq("")
    expect(buffer.active?).to be false
  end

  it "clears on an empty reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[m")

    expect(buffer.prefix).to eq("")
  end

  it "clears on a zero-padded reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[00m")

    expect(buffer.prefix).to eq("")
  end

  it "treats an omitted trailing parameter as zero" do
    buffer.consume("\e[31m")
    buffer.consume("\e[1;m")

    expect(buffer.prefix).to eq("\e[1;m")
    expect(buffer.active?).to be true
  end

  it "treats a leading empty parameter as a reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[;31m")

    expect(buffer.prefix).to eq("\e[;31m")
  end

  it "clears on a sequence of empty parameters" do
    buffer.consume("\e[31m")
    buffer.consume("\e[;m")

    expect(buffer.prefix).to eq("")
  end

  it "does not treat an empty 256-color index as a reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[38;5;m")

    expect(buffer.prefix).to eq("\e[31m\e[38;5;m")
  end

  it "keeps sequences that reset one attribute" do
    buffer.consume("\e[31m")
    buffer.consume("\e[39m")

    expect(buffer.prefix).to eq("\e[31m\e[39m")
    expect(buffer.active?).to be true
  end

  it "keeps a reset combined with attributes" do
    buffer.consume("\e[0;31m")

    expect(buffer.prefix).to eq("\e[0;31m")
    expect(buffer.active?).to be true
  end

  it "handles colon-separated truecolor parameters" do
    buffer.consume("\e[38:2::255:0:0m")

    expect(buffer.prefix).to eq("\e[38:2::255:0:0m")
  end

  it "does not treat a 256-color index of zero as a reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[38;5;0m")

    expect(buffer.prefix).to eq("\e[31m\e[38;5;0m")
  end

  it "does not treat truecolor zero components as a reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[38;2;255;0;0m")

    expect(buffer.prefix).to eq("\e[31m\e[38;2;255;0;0m")
  end

  it "does not treat background truecolor zero components as a reset" do
    buffer.consume("\e[18m")
    buffer.consume("\e[48;2;0;0;0m")

    expect(buffer.prefix).to eq("\e[18m\e[48;2;0;0;0m")
  end

  it "does not treat an underline color index of zero as a reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[58;5;0m")

    expect(buffer.prefix).to eq("\e[31m\e[58;5;0m")
  end

  it "does not treat underline truecolor zero components as a reset" do
    buffer.consume("\e[31m")
    buffer.consume("\e[58;2;255;0;0m")

    expect(buffer.prefix).to eq("\e[31m\e[58;2;255;0;0m")
  end

  it "handles colon-separated underline truecolor parameters" do
    buffer.consume("\e[58:2::255:0:0m")

    expect(buffer.prefix).to eq("\e[58:2::255:0:0m")
  end

  it "resets when zero is a top-level parameter before a color" do
    buffer.consume("\e[31m")
    buffer.consume("\e[0;38;5;0m")

    expect(buffer.prefix).to eq("\e[0;38;5;0m")
  end

  it "consumes multiple sequences in order" do
    buffer.consume("\e[31m\e[1m")
    expect(buffer.prefix).to eq("\e[31m\e[1m")

    buffer.consume("\e[0m\e[34m")
    expect(buffer.prefix).to eq("\e[34m")
  end

  it "returns a snapshot that later consumption does not change" do
    buffer.consume("\e[31m")
    snapshot = buffer.prefix

    buffer.consume("\e[34m")

    expect(snapshot).to eq("\e[31m")
    expect(buffer.prefix).to eq("\e[31m\e[34m")
  end

  it "ignores non-SGR sequences" do
    buffer.consume("\e[2K")

    expect(buffer.prefix).to eq("")
  end
end
