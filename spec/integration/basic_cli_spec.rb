# frozen_string_literal: true

require "spec_helper"

describe "basic cli" do
  include_context "integration environment"

  include_examples "CLI scenario", {
    name: "single passing spec",
    specs: { "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }' },
    args: ["-w", "1"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "single failing spec",
    specs: { "fail_spec.rb" => 'RSpec.describe("Fail") { it("breaks") { expect(1).to eq(2) } }' },
    args: ["-w", "1"],
    expect_exit: 1,
    expect_output: "0 passed, 1 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "multiple specs with multiple workers",
    specs: {
      "a_spec.rb" => 'RSpec.describe("A") { it("passes") { expect(true).to be(true) } }',
      "b_spec.rb" => 'RSpec.describe("B") { it("passes") { expect(true).to be(true) } }',
      "c_spec.rb" => 'RSpec.describe("C") { it("passes") { expect(true).to be(true) } }'
    },
    args: ["-w", "2"],
    expect_exit: 0,
    expect_output: "3 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "mixed results",
    specs: {
      "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }',
      "fail_spec.rb" => 'RSpec.describe("Fail") { it("breaks") { expect(1).to eq(2) } }',
      "pending_spec.rb" => 'RSpec.describe("Pending") { it("is pending") { pending "later"; fail } }'
    },
    args: ["-w", "2"],
    expect_exit: 1,
    expect_output: "1 passed, 1 failed, 1 pending"
  }

  include_examples "CLI scenario", {
    name: "with seed option",
    specs: { "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }' },
    args: ["-w", "1", "-s", "42"],
    expect_exit: 0,
    expect_output: "seed 42"
  }

  include_examples "CLI scenario", {
    name: "--no-shuffle option keeps spec files in the order given",
    specs: {
      "a_spec.rb" => 'RSpec.describe("A") { it("passes") { expect(true).to be(true) } }',
      "b_spec.rb" => 'RSpec.describe("B") { it("passes") { expect(true).to be(true) } }',
      "c_spec.rb" => 'RSpec.describe("C") { it("passes") { expect(true).to be(true) } }'
    },
    # Seed 1 shuffles these explicit args to c, b, a when shuffling is enabled.
    args: ["-w", "1", "--verbose", "-s", "1", "--no-shuffle", "c_spec.rb", "a_spec.rb", "b_spec.rb"],
    expect_exit: 0,
    expect_output: /Assigning .*c_spec\.rb to worker 1.*Assigning .*a_spec\.rb to worker 1.*Assigning .*b_spec\.rb to worker 1/m
  }

  include_examples "CLI scenario", {
    name: "--print-slowest param",
    specs: {
      "a_spec.rb" => "RSpec.describe('test --print-slowest') {\n it('works') { expect(true).to be(true) }\n it('fails') { expect(false).to be(true) }\n xit('pending') { expect(false).to be(true) } }"
    },
    args: ["--print-slowest", "10"],
    expect_exit: 1,
    expect_output: ["Slowest 10 specs", "test --print-slowest works", "a_spec.rb:2", "test --print-slowest fails", "a_spec.rb:3", "1 passed, 1 failed, 1 pending"]
  }

  include_examples "CLI scenario", {
    name: "--example-status-persistence",
    specs: {
      "a_spec.rb" => "RSpec.describe('test --print-slowest') {\n it('works') { expect(true).to be(true) }\n }",
    },
    args: ["--example-status-persistence", ".example_statuses"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending",
    expect_proc: proc do
      expect(File.exist?(".example_statuses")).to be true
      expect(File.readlines(".example_statuses").detect { |line| line.include?('passed') }).not_to be_nil
    end
  }

  include_examples "CLI scenario", {
    name: "--require",
    specs: { "some_helper.rb" => "puts 'Hello World'", "another_helper.rb" => "puts 'Mostly Harmless'" },
    args: ["-w", "1", "--require", "./some_helper.rb", "--require", "./another_helper.rb"],
    expect_exit: 0,
    expect_output: ["Hello World", "Mostly Harmless"]
  }
end
