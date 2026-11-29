# frozen_string_literal: true

require "fileutils"
require "open3"
require "timeout"
require "tmpdir"

RSpec.shared_context "integration environment" do
  let(:spec_dir) { Dir.mktmpdir("conductor_integration") }
  let(:exe_path) { File.expand_path("../../exe/rspec-conductor", __dir__) }

  after do
    FileUtils.remove_entry(spec_dir)
  end

  def create_spec_file(name, content)
    path = File.join(spec_dir, name)
    File.write(path, content)
    path
  end

  def run_conductor(args:, timeout: 10, &block)
    Dir.chdir(spec_dir) do
      cmd = [exe_path, *args, '.']
      output, status = Timeout.timeout(timeout) do
        Open3.capture2e(*cmd)
      end
      instance_exec(&block) if block
      { output: output.encode("utf-8", invalid: :replace), exit_code: status.exitstatus }
    end
  end
end

RSpec.shared_examples "CLI scenario" do |scenario|
  it scenario[:name], :aggregate_failures do
    scenario[:specs].each { |name, content| create_spec_file(name, content) }

    result = run_conductor(args: scenario[:args], &scenario[:expect_proc])

    expect(result[:exit_code]).to eq(scenario[:expect_exit])
    Array(scenario[:expect_output]).each do |expected_output|
      if expected_output.is_a?(Regexp)
        expect(RSpec::Conductor::Util::ANSI.visible_chars(result[:output])).to match(expected_output)
      else
        expect(RSpec::Conductor::Util::ANSI.visible_chars(result[:output])).to include(expected_output)
      end
    end
  end
end
