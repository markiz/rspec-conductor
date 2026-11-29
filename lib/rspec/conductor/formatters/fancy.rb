# frozen_string_literal: true

require "pathname"

module RSpec
  module Conductor
    module Formatters
      class Fancy < Base
        MAX_DOT_ROWS = 10

        def self.recommended?
          $stdout.tty? && $stdout.winsize[0] >= 30 && $stdout.winsize[1] >= 80
        end

        def initialize(worker_number_offset:, worker_count:, **kwargs)
          @terminal = Util::Terminal.new
          @dots_string = +""

          @progress_bar_line = @terminal.line
          @terminal.puts
          @workers_box = @terminal.box
          @worker_lines = worker_count.times.to_h { |i| [worker_number_offset + i + 1, @workers_box.line] }
          @terminal.puts
          @dots_line = @terminal.line(truncate: false, max_rows: MAX_DOT_ROWS)
          @terminal.puts
          @last_failure_line = @terminal.line(truncate: false)
          @stdout_line = @terminal.puts nil
          @stderr_line = @terminal.puts nil
          @shutdown_line = @terminal.puts nil

          super(**kwargs)
        end

        def handle_worker_message(worker_process, message, suite_run)
          public_send(message[:type], worker_process, message) if respond_to?(message[:type])
          redraw(worker_process, suite_run)
        end

        def example_passed(_worker_process, _message)
          dot ".", :green
        end

        def example_failed(_worker_process, _message)
          dot "F", :red
        end

        def example_retried(_worker_process, _message)
          dot "R", :magenta
        end

        def example_pending(_worker_process, _message)
          dot "*", :yellow
        end

        def handle_worker_stdout(worker_number, string)
          @stdout_line.update("STDOUT: [worker #{worker_number}]: #{sanitize(string)}")
        end

        def handle_worker_stderr(worker_number, string)
          @stderr_line.update("STDERR: [worker #{worker_number}]: #{sanitize(string)}")
        end

        def print_shutdown_banner
          @shutdown_line.update("Shutting down... (press ctrl-c again to force quit)")
        end

        private

        def redraw(worker_process, suite_run)
          update_worker_status_line(worker_process)
          update_suite_run_line(suite_run)
          update_failures_line(suite_run)
          @terminal.redraw
          @terminal.scroll_to_bottom
        end

        def dot(text, color)
          @dots_string << colorize(text, color)
          @dots_line.update(@dots_string, redraw: false)
        end

        def update_worker_status_line(worker_process)
          status = colorize("Worker #{worker_process.number}: ", :cyan)
          status += if worker_process.status == :shut_down
                      "(finished)"
                    elsif worker_process.status == :terminated
                      colorize("(terminated)", :red)
                    elsif worker_process.current_spec
                      sanitize(relative_path(worker_process.current_spec))
                    else
                      "(idle)"
                    end

          @worker_lines[worker_process.number].update(status, redraw: false)
        end

        def update_suite_run_line(suite_run)
          pct = suite_run.spec_file_processed_percentage
          bar_width = [tty_width - 20, 20].max
          filled = (pct * bar_width).floor
          empty = bar_width - filled

          percentage = " %3d%% (%d/%d)" % [(pct * 100).floor, suite_run.spec_files_processed, suite_run.spec_files_total]
          bar = colorize("[", :reset) + colorize("▓", :green) * filled + colorize(" ", :reset) * empty + colorize("]", :reset)

          @progress_bar_line.update(bar + percentage, redraw: false)
        end

        def update_failures_line(suite_run)
          last_failure = suite_run.failures.last
          return unless last_failure

          failure_components = []
          failure_components << colorize("Most recent failure:", :red)
          failure_components << "  #{sanitize(last_failure.description)}"
          failure_components << "  #{sanitize(last_failure.location)}"

          if last_failure.exception_class || last_failure.message
            detail = [sanitize(last_failure.exception_class), sanitize(last_failure.message)].compact.join(": ")
            failure_components << "  #{detail}"
          end

          if last_failure.backtrace&.any?
            failure_components << "  Backtrace:"
            last_failure.backtrace.first(10).each { |line| failure_components << "    #{sanitize(line)}" }
          end

          @last_failure_line.update(failure_components.join("\n"), redraw: false)
        end

        def relative_path(filename)
          Pathname(filename).relative_path_from(Conductor.root).to_s
        end
      end
    end
  end
end
