# frozen_string_literal: true

module RSpec
  module Conductor
    module Formatters
      class Base
        def initialize(**_kwargs)
        end

        def handle_worker_message(_worker_process, _message, _suite_run)
        end

        def print_startup_banner(worker_count:, seed:, spec_files_count:)
        end

        def print_summary(suite_run, seed:, success:)
        end

        def print_slowest(suite_run, n)
        end

        def handle_worker_stdout(worker_number, string)
        end

        def handle_worker_stderr(worker_number, string)
        end

        def print_debug(string)
        end

        def print_retry_message(message)
        end

        def print_shutdown_banner
        end
      end
    end
  end
end
