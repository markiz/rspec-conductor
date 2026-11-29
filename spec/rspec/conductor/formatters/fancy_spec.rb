# frozen_string_literal: true

require "spec_helper"
require "stringio"

describe RSpec::Conductor::Formatters::Fancy do
  let(:output) { StringIO.new }
  let(:suite_run) { RSpec::Conductor::SuiteRun.new }
  let(:worker_process) { RSpec::Conductor::WorkerProcess.new(number: 1) }
  let(:formatter) { described_class.new(worker_count: 1, worker_number_offset: 0) }

  around do |example|
    original_stdout = $stdout
    $stdout = output
    example.run
  ensure
    $stdout = original_stdout
  end

  def visible_output
    RSpec::Conductor::Util::ANSI.visible_chars(output.string)
  end

  it "shows the description when a spec file fails to load" do
    message = {
      type: :spec_error,
      file: "spec/broken_spec.rb",
      error_class: "RuntimeError",
      error_message: "boom while loading",
      backtrace: ["spec/broken_spec.rb:1"]
    }
    suite_run.spec_file_error(message)

    formatter.handle_worker_message(worker_process, message, suite_run)

    expect(visible_output).to include("Most recent failure:")
    expect(visible_output).to include("Spec file crashed with error: RuntimeError:boom while loading")
    expect(visible_output).to include("spec/broken_spec.rb")
  end

  it "shows the description when a non-example exception happens" do
    message = {
      type: :non_example_exception,
      exception_class: "RuntimeError",
      message: "suite boom",
      context_description: "a `before(:suite)` hook",
      backtrace: ["spec/spec_helper.rb:1"]
    }
    suite_run.non_example_exception(message)

    formatter.handle_worker_message(worker_process, message, suite_run)

    expect(visible_output).to include("Most recent failure:")
    expect(visible_output).to include("a `before(:suite)` hook: RuntimeError: suite boom")
  end

  it "still shows the description of a failed example" do
    message = {
      type: :example_failed,
      description: "Failing fails",
      location: "spec/failing_spec.rb:2",
      exception_class: "RSpec::Expectations::ExpectationNotMetError",
      message: "expected: 2\n     got: 1",
      backtrace: ["spec/failing_spec.rb:2"]
    }
    suite_run.example_failed(message)

    formatter.handle_worker_message(worker_process, message, suite_run)

    expect(visible_output).to include("Most recent failure:")
    expect(visible_output).to include("Failing fails")
  end
end
