# frozen_string_literal: true

require "spec_helper"

describe "rspec options" do
  include_context "integration environment"

  include_examples "CLI scenario", {
    name: "--pattern rspec configuration option",
    specs: {
      "aaa_spec.rb" => 'RSpec.describe("AAA") { it("passes") { expect(true).to be(true) } }',
      "abb_spec.rb" => 'RSpec.describe("ABB") { it("fails") { expect(true).to be(false) } }',
    },
    args: ["--", "--pattern", "aa*_spec.rb"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "--exclude-pattern rspec configuration option",
    specs: {
      "aaa_spec.rb" => 'RSpec.describe("AAA") { it("passes") { expect(true).to be(true) } }',
      "abb_spec.rb" => 'RSpec.describe("ABB") { it("fails") { expect(true).to be(false) } }',
    },
    args: ["--", "--exclude-pattern", "ab*_spec.rb"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "--tag rspec configuration option",
    specs: {
      "aaa_spec.rb" => 'RSpec.describe("AAA") { it("passes", :to_run) { expect(true).to be(true) } }',
      "bbb_spec.rb" => 'RSpec.describe("BBB") { it("fails") { expect(true).to be(false) } }',
    },
    args: ["--", "--tag=to_run"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "run_all_when_everything_filtered rspec configuration option",
    specs: {
      "spec_helper.rb" => "RSpec.configure { |config| config.run_all_when_everything_filtered = true }",
      "aaa_spec.rb" => 'RSpec.describe("AAA") { it("does not match the tag") { expect(true).to be(true) }  }',
    },
    args: ["--postfork-require", "spec_helper.rb", "--verbose", "--", "--tag=to_run"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "run_all_when_everything_filtered inert when there is something to run",
    specs: {
      "spec_helper.rb" => "RSpec.configure { |config| config.run_all_when_everything_filtered = true }",
      "aaa_spec.rb" => 'RSpec.describe("AAA") { it("does not match the tag") { expect(true).to be(false) }; it("matches the tag", :to_run) { expect(true).to be(true) } }',
    },
    args: ["--postfork-require", "spec_helper.rb", "--verbose", "--", "--tag=to_run"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "--tag rspec configuration option used to include certain tags",
    specs: {
      "aaa_spec.rb" => 'RSpec.describe("AAA") { it("passes") { expect(true).to be(true) } }',
      "bbb_spec.rb" => 'RSpec.describe("BBB") { it("fails", :to_skip) { expect(true).to be(false) } }',
    },
    args: ["--", "--tag=~to_skip"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "inclusion filter using the colon symbol",
    specs: {
      "aaa_spec.rb" => "RSpec.describe do\nit('passes') { expect(true).to be(true) }\nit('fails') { expect(true).to be(false) }\nend",
    },
    args: ["aaa_spec.rb:2"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }
end
