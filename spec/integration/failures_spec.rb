# frozen_string_literal: true

require "spec_helper"

describe "failure reporting" do
  include_context "integration environment"

  include_examples "CLI scenario", {
    name: "syntax error in a spec file",
    specs: {
      "broken_spec.rb" => 'RSpec.describe("Broken") { it("nope") { expect(true).to be(true) }'
    },
    args: ["-w", "1"],
    expect_exit: 1,
    expect_output: [/Failures:.*broken_spec\.rb/m, /Failures:.*(?:syntax error|SyntaxError)/m, /rspec .*broken_spec\.rb/]
  }

  include_examples "CLI scenario", {
    name: "spec file load error in the fancy formatter",
    specs: {
      "boom_spec.rb" => 'raise "boom while loading"'
    },
    args: ["-w", "1", "--formatter", "fancy"],
    expect_exit: 1,
    expect_output: ["Most recent failure:", "Spec file crashed with error: RuntimeError:boom while loading", "boom_spec.rb", "Suite: FAILED"]
  }

  include_examples "CLI scenario", {
    name: "exit! in a spec file",
    specs: {
      "exit_spec.rb" => 'RSpec.describe("Exit") { it("exits immediately") { exit!(99) } }'
    },
    args: ["-w", "1"],
    expect_exit: 1,
    expect_output: ["Worker 1 crashed", "exit status 99", /Failures:.*exit_spec\.rb/m, /rspec .*exit_spec\.rb/]
  }
end
