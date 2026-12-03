# frozen_string_literal: true

module RSpec
  module Conductor
    module Formatters
      class Base
        include Util::ANSI

        def initialize(**_kwargs)
        end

        def handle_worker_message(_worker_process, _message, _suite_run)
        end

        def print_startup_banner(worker_count:, seed:, spec_files_count:)
          puts "RSpec Conductor starting with #{worker_count} workers (seed: #{seed})"
          puts "Running #{spec_files_count} spec files\n\n"
        end

        def print_summary(suite_run, seed:, success:)
          puts "\n\n"
          puts "Randomized with seed #{seed}"
          puts "#{colorize("#{suite_run.examples_passed} passed", :green)}, #{colorize("#{suite_run.examples_failed} failed", :red)}, #{colorize("#{suite_run.examples_pending} pending", :yellow)}"
          puts colorize("Worker crashes: #{suite_run.worker_crashes}", :red) if suite_run.worker_crashes.positive?

          if suite_run.failures.any?
            puts "\nFailures:\n\n"
            suite_run.failures.each_with_index do |failure, i|
              puts "  #{i + 1}) #{sanitize(failure.description)}"
              puts colorize("     #{sanitize(failure.message)}", :red) if failure.message
              puts colorize("     #{sanitize(failure.location)}", :cyan) if failure.location
              if failure.backtrace&.any?
                puts "     Backtrace:"
                failure.backtrace.each { |line| puts "       #{sanitize(line)}" }
              end
              puts
            end
          end

          puts "Specs took: #{suite_run.specs_runtime.round(2)}s"
          puts "Total runtime: #{suite_run.total_runtime.round(2)}s"
          puts "Suite: #{success ? colorize("PASSED", :green) : colorize("FAILED", :red)}"

          locations = suite_run.failures.map { |failure| sanitize(failure.location) }.compact
          if locations.any?
            puts ""
            puts "To rerun failed examples:"
            puts "  rspec #{locations.join(" ")}"
          end
        end

        def print_slowest(suite_run, n)
          puts "\n\n"
          puts "Slowest #{n} specs:"
          suite_run.example_stats.select { |e| e[:run_time] }.sort_by { |e| -e[:run_time] }.take(n).each_with_index do |e, i|
            puts "%3d. (%8.2fms) %s @ %s" % [i + 1, e[:run_time] * 1000, colorize(sanitize(e[:description]), :dim), colorize(sanitize(e[:location]), :cyan)]
          end
        end

        def handle_worker_stdout(worker_number, string)
          puts "[worker #{worker_number}] #{sanitize(string)}"
        end

        def handle_worker_stderr(worker_number, string)
          $stderr.puts "[worker #{worker_number}] #{sanitize(string)}"
        end

        def print_debug(string)
          $stderr.puts sanitize(string)
        end

        def print_retry_message(message)
          puts <<~EOM
            \nRetried: #{sanitize(message[:description])}
              #{sanitize(message[:location])}
              #{sanitize(message[:exception_class])}: #{sanitize(message[:message])}
              Backtrace:
            #{message[:backtrace].map { |line| "    #{sanitize(line)}" }.join("\n")}
          EOM
        end

        def print_shutdown_banner
          puts "Shutting down... (press ctrl-c again to force quit)"
        end

        def colorize(string, colors, **kwargs)
          $stdout.tty? ? super(string, colors, **kwargs) : string
        end
      end
    end
  end
end
