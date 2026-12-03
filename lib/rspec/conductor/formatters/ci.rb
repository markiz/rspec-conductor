# frozen_string_literal: true

module RSpec
  module Conductor
    module Formatters
      class CI < Base
        DEFAULT_PRINTOUT_INTERVAL = 10

        # @option printout_interval how often a printout happens, in seconds
        def initialize(printout_interval: DEFAULT_PRINTOUT_INTERVAL, **kwargs)
          @printout_interval = printout_interval
          @last_printout = Time.now

          super(**kwargs)
        end

        def handle_worker_message(_worker_process, message, suite_run)
          public_send(message[:type], message) if respond_to?(message[:type])
          print_status(suite_run) if @last_printout + @printout_interval < Time.now
        end

        def print_status(suite_run)
          @last_printout = Time.now
          pct = suite_run.spec_file_processed_percentage

          puts "-" * tty_width
          puts "Current status [#{Time.now.strftime("%H:%M:%S")}]:"
          puts "Processed: #{suite_run.spec_files_processed} / #{suite_run.spec_files_total} (#{(pct * 100).floor}%)"
          puts "#{suite_run.examples_passed} passed, #{suite_run.examples_failed} failed, #{suite_run.examples_pending} pending"
          if suite_run.failures.any?
            puts "Failures:\n"
            suite_run.failures.each_with_index do |failure, i|
              puts "  #{i + 1}) #{sanitize(failure.description)}"
              puts "     #{sanitize(failure.location)}" if failure.location
              puts "     #{sanitize(failure.message)}" if failure.message
              if failure.backtrace&.any?
                puts "     Backtrace:"
                failure.backtrace.each { |line| puts "       #{sanitize(line)}" }
              end
              puts
            end
          end
          puts "-" * tty_width
        end
      end

      register 'ci', CI
    end
  end
end
