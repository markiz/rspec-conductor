# frozen_string_literal: true

require "spec_helper"

describe "formatters" do
  include_context "integration environment"

  include_examples "CLI scenario", {
    name: "plain formatter shows dots",
    specs: {
      "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }',
      "fail_spec.rb" => 'RSpec.describe("Fail") { it("breaks") { expect(1).to eq(2) } }',
      "pending_spec.rb" => 'RSpec.describe("Pending") { it("waits") { pending "later"; fail } }'
    },
    args: ["-w", "1", "--formatter", "plain"],
    expect_exit: 1,
    expect_output: "1 passed, 1 failed, 1 pending"
  }

  include_examples "CLI scenario", {
    name: "ci formatter shows something",
    specs: {
      "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }',
      "pending_spec.rb" => 'RSpec.describe("Pending") { it("waits") { pending "later"; fail } }'
    },
    args: ["-w", "1", "--formatter", "ci"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 1 pending"
  }

  include_examples "CLI scenario", {
    name: "fancy formatter shows something (doesn't crash, at least)",
    specs: {
      "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }',
      "pending_spec.rb" => 'RSpec.describe("Pending") { it("waits") { pending "later"; fail } }'
    },
    args: ["-w", "1", "--formatter", "fancy"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 1 pending"
  }

  include_examples "CLI scenario", {
    name: "fancy formatter with --offset (regression test)",
    specs: { "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }' },
    args: ["-w", "1", "--offset", "1", "--formatter", "fancy"],
    expect_exit: 0,
    expect_output: ["Worker 2", "1 passed, 0 failed, 0 pending"]
  }
end
