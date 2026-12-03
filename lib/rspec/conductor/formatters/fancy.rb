# frozen_string_literal: true

require "pathname"

module RSpec
  module Conductor
    module Formatters
      class Fancy < Base
        MAX_DOT_ROWS = 10
        DEFAULT_REDRAW_INTERVAL = 1.0 / 30
        URGENT_MESSAGE_TYPES = %i[
          worker_assigned_spec
          worker_shut_down
          non_example_exception
          spec_error
          example_failed
        ].freeze

        def self.recommended?
          $stdout.tty? && $stdout.winsize[0] >= 30 && $stdout.winsize[1] >= 80
        end

        def initialize(worker_number_offset:, worker_count:, redraw_interval: DEFAULT_REDRAW_INTERVAL, **kwargs)
          @redraw_interval = redraw_interval
          @last_redraw_at = nil
          @suite_run = nil
          @workers = {}
          @stdout_content = nil
          @stderr_content = nil
          @shutdown_content = nil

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
          type = message[:type].to_sym
          @last_redraw_at = nil if URGENT_MESSAGE_TYPES.include?(type)
          public_send(type, worker_process, message) if respond_to?(type)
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
          @stdout_content = "STDOUT: [worker #{worker_number}]: #{sanitize(string)}"
          force_redraw
        end

        def handle_worker_stderr(worker_number, string)
          @stderr_content = "STDERR: [worker #{worker_number}]: #{sanitize(string)}"
          force_redraw
        end

        def print_shutdown_banner
          @shutdown_content = "Shutting down... (press ctrl-c again to force quit)"
          force_redraw
        end

        def print_summary(suite_run, seed:, success:)
          force_redraw(suite_run)
          super
        end

        private

        def redraw(worker_process = nil, suite_run = nil)
          @suite_run = suite_run if suite_run
          @workers[worker_process.number] = worker_process if worker_process
          return unless redraw_due?

          render_frame(suite_run)
          @terminal.redraw
          @terminal.scroll_to_bottom
          @last_redraw_at = monotonic_now
        end

        def redraw_due?
          @last_redraw_at.nil? || monotonic_now - @last_redraw_at >= @redraw_interval
        end

        def monotonic_now
          Process.clock_gettime(Process::CLOCK_MONOTONIC)
        end

        def force_redraw(suite_run = @suite_run)
          @last_redraw_at = nil
          redraw(nil, nil)
        end

        # Renders every line from the current formatter state. No per-event
        # dirtiness tracking: the state is the source of truth and each frame
        # simply rebuilds the view.
        def render_frame(suite_run)
          update_suite_run_line(suite_run) if suite_run
          update_worker_lines
          @dots_line.update(@dots_string, redraw: false)
          update_failures_line(suite_run) if suite_run
          @stdout_line.update(@stdout_content, redraw: false)
          @stderr_line.update(@stderr_content, redraw: false)
          @shutdown_line.update(@shutdown_content, redraw: false)
        end

        def dot(text, color)
          @dots_string << colorize(text, color)
        end

        def update_worker_lines
          @worker_lines.each do |number, line|
            worker = @workers[number]
            content = worker ? worker_status_content(worker) : ""
            line.update(content, redraw: false)
          end
        end

        def worker_status_content(worker_process)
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
          status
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

      register 'fancy', Fancy
    end
  end
end
