# frozen_string_literal: true

require "spec_helper"

describe "suite hooks" do
  include_context "integration environment"

  include_examples "CLI scenario", {
    name: "rspec before(:suite) hooks",
    specs: {
      "spec_helper.rb" => 'RSpec.configure { |c| c.before(:suite) { $before_suite_hook_ran = true } }',
      "pass_spec.rb" => 'RSpec.describe("RSpec before suite hooks") { it("work") { expect($before_suite_hook_ran).to be(true) } }'
    },
    args: ["-w", "1", "--verbose", "--postfork-require", "spec_helper.rb"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "before(:suite) failure fails the run",
    specs: {
      "spec_helper.rb" => 'RSpec.configure { |c| c.before(:suite) { raise "before suite boom" } }',
      "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }'
    },
    args: ["-w", "1", "--postfork-require", "spec_helper.rb"],
    expect_exit: 1,
    expect_output: ["before(:suite)", "spec_helper.rb", "0 passed, 0 failed, 0 pending", "Failures:", "Suite: FAILED"]
  }

  include_examples "CLI scenario", {
    name: "after(:suite) failure fails the run",
    specs: {
      "spec_helper.rb" => 'RSpec.configure { |c| c.after(:suite) { raise "after suite boom" } }',
      "pass_spec.rb" => 'RSpec.describe("Pass") { it("works") { expect(1).to eq(1) } }'
    },
    args: ["-w", "1", "--postfork-require", "spec_helper.rb"],
    expect_exit: 1,
    expect_output: ["after(:suite)", "spec_helper.rb", "1 passed, 0 failed, 0 pending", "Failures:", "Suite: FAILED"]
  }
end
