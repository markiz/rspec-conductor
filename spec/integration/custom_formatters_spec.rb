# frozen_string_literal: true

require "spec_helper"

describe "Custom formatters support" do
  include_context "integration environment"

  include_examples "CLI scenario", {
    name: "implementing a super excited formatter with positional args",
    specs: {
      "super_formatter.rb" => <<~RUBY,
        module RSpec
          module Conductor
            module Formatters
              class Super < Base
                include Util::ANSI

                def initialize(args: [], **kwargs)
                  @message_prefix = args[0] || ''
                end

                def handle_worker_message(_worker_process, message, _suite_run)
                  public_send(message[:type], message) if respond_to?(message[:type])
                end

                def example_passed(message)
                  puts "\#{colorize("\#{@message_prefix}GREAT SUCCESS:", :green)} \#{message[:description]}"
                end

                def example_failed(message)
                  puts "\#{colorize("\#{@message_prefix}FAILURE:", :red)} \#{message[:description]}"
                end

                def example_pending(message)
                  puts "\#{colorize("\#{@message_prefix}IGNORED:", :yellow)} \#{message[:description]}"
                end
              end

              register 'super', Super
            end
          end
        end
      RUBY
      "simple_spec.rb" => <<~RUBY
        RSpec.describe do
          it("is successful") { expect(1).to eq(1) }
          it("is also successful") { expect(2).to eq(2) }
          it("is failing") { expect(true).to eq(false) }
          xit("is pending") { expect(true).to eq(false) }
        end
      RUBY
    },
    args: ["--require", "./super_formatter", "-w", "1", "--formatter", "super:GIGA"],
    expect_exit: 1,
    expect_output: [
      "GIGAGREAT SUCCESS: is successful",
      "GIGAGREAT SUCCESS: is also successful",
      "GIGAFAILURE: is failing",
      "GIGAIGNORED: is pending"
    ]
  }
end
