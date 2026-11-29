# frozen_string_literal: true

require "spec_helper"

describe "encoding handling" do
  include_context "integration environment"

  include_examples "CLI scenario", {
    name: "example description containing invalid UTF-8 bytes",
    specs: {
      "binary_description_spec.rb" => <<~RUBY
        name = "r\\xFFsum\\xFF.txt".b
        RSpec.describe("archive") { it("lists \#{name}") { expect(1).to eq(1) } }
      RUBY
    },
    args: ["-w", "1"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "binary description with profile_examples and Encoding.default_internal",
    specs: {
      "spec_helper.rb" => "Encoding.default_internal = Encoding::UTF_8\nRSpec.configure { |c| c.profile_examples = 10 }\n",
      "binary_description_spec.rb" => <<~RUBY
        name = "r\\xC3\\xA9sum\\xC3\\xA9.txt".b
        RSpec.describe("archive") { it("lists \#{name}") { expect(1).to eq(1) } }
      RUBY
    },
    args: ["-w", "1", "--postfork-require", "spec_helper.rb", "--verbose"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }

  include_examples "CLI scenario", {
    name: "binary worker stdout/stderr",
    specs: {
      "server_env.rb" => "$stdout.set_encoding(Encoding::UTF_8)\n$stderr.set_encoding(Encoding::UTF_8)",
      "binary_stdout_spec.rb" => <<~RUBY
        RSpec.describe "binary stdout" do
          it("writes raw bytes") do
            $stdout.binmode
            $stdout.write("boom \\xFF\\n")
            $stdout.flush
            $stderr.binmode
            $stderr.write("boom \\xFF\\n")
            $stderr.flush
            expect(1).to eq 1
          end
        end
      RUBY
    },
    args: ["-w", "1", "--formatter", "plain", "--prefork-require", "server_env.rb"],
    expect_exit: 0,
    expect_output: "1 passed, 0 failed, 0 pending"
  }
end
