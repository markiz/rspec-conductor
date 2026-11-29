# frozen_string_literal: true

module RSpec
  module Conductor
    class SuiteRun
      Failure = Struct.new(:description, :location, :message, :exception_class, :backtrace, keyword_init: true)

      attr_accessor :examples_passed, :examples_failed, :examples_pending, :worker_crashes, :failures, :started_at, :spec_files_total, :spec_files_processed, :example_stats

      def initialize
        @examples_passed = 0
        @examples_failed = 0
        @examples_pending = 0
        @worker_crashes = 0
        @failures = []
        @started_at = Time.now
        @specs_started_at = nil
        @specs_completed_at = nil
        @spec_files_total = 0
        @spec_files_processed = 0
        @example_stats = []
      end

      def success?
        @examples_failed.zero? && @failures.empty? && @worker_crashes.zero? && @spec_files_total == @spec_files_processed
      end

      def example_passed(message)
        @example_stats << message.slice(:id, :location, :run_time, :description).merge(status: "passed")
        @examples_passed += 1
      end

      def example_failed(message)
        @example_stats << message.slice(:id, :location, :run_time, :description).merge(status: "failed")
        @examples_failed += 1
        @failures << Failure.new(
          description: message[:description],
          location: message[:location],
          message: message[:message],
          exception_class: message[:exception_class],
          backtrace: message[:backtrace]
        )
      end

      def example_pending(message)
        @example_stats << message.slice(:id, :location).merge(status: "pending")
        @examples_pending += 1
      end

      def example_filtered(message)
        @example_stats << message.slice(:id, :location).merge(status: nil)
      end

      def spec_file_assigned
        @specs_started_at ||= Time.now
      end

      def spec_file_complete
        @spec_files_processed += 1
      end

      def spec_file_error(message)
        @failures << Failure.new(
          description: "Spec file crashed with error: #{message[:error_class]}:#{message[:error_message]}",
          location: message[:file],
          backtrace: message[:backtrace]
        )
      end

      def non_example_exception(message)
        @failures << Failure.new(
          description: [message[:context_description], message[:exception_class], message[:message]].compact.join(": "),
          backtrace: message[:backtrace]
        )
      end

      def spec_file_processed_percentage
        return 0.0 if @spec_files_total.zero?

        @spec_files_processed.to_f / @spec_files_total
      end

      def worker_crashed(message)
        @failures << Failure.new(
          description: "Worker #{message[:number]} crashed during spec execution with exit status #{message[:status]} / signal #{message[:signal]}",
          location: message[:file]
        )
        @worker_crashes += 1
      end

      def suite_complete
        @specs_completed_at ||= Time.now
      end

      def specs_runtime
        ((@specs_completed_at || Time.now) - (@specs_started_at || @started_at)).to_f
      end

      def total_runtime
        ((@specs_completed_at || Time.now) - @started_at).to_f
      end
    end
  end
end
