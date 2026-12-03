# frozen_string_literal: true

module RSpec
  module Conductor
    class Server
      MAX_SEED = 2**16

      # @option worker_count [Integer] How many workers to spin
      # @option rspec_args [Array<String>] A list of rspec options
      # @option worker_number_offset [Integer] Start worker numbering with an offset
      # @option prefork_require [String] File required prior to forking
      # @option postfork_require [String, Symbol] File required after forking
      # @option first_is_1 [Boolean] TEST_ENV_NUMBER for the first worker is "1" instead of ""
      # @option seed [Integer] Set a predefined starting seed
      # @option fail_fast_after [Integer, NilClass] Shut down the workers after a certain number of failures
      # @option formatters [Array<String>] List of formatters to use
      # @option verbose [Boolean] Use especially verbose output
      # @option display_retry_backtraces [Boolean] Display backtraces for specs retried via rspec-retry
      # @option print_slowest_count [Integer] Print slowest specs in the end of the suite
      def initialize(worker_count:, rspec_args:, **opts)
        @worker_count = worker_count
        @worker_number_offset = opts.fetch(:worker_number_offset, 0)
        @prefork_require = opts.fetch(:prefork_require, nil)
        @postfork_require = opts.fetch(:postfork_require, nil)
        @first_is_1 = opts.fetch(:first_is_1, Conductor.default_first_is_1?)
        @seed = opts[:seed] || (Random.new_seed % MAX_SEED)
        @fail_fast_after = opts.fetch(:fail_fast_after, nil)
        @display_retry_backtraces = opts.fetch(:display_retry_backtraces, false)
        @print_slowest_count = opts.fetch(:print_slowest_count, nil)
        @example_status_persistence_path = opts.fetch(:example_status_persistence_path, nil)
        @verbose = opts.fetch(:verbose, false)

        @rspec_args = rspec_args
        @worker_processes = []
        @spec_queue = []

        formatter_names = opts[:formatters]&.any? ? opts[:formatters] : [default_formatter]
        formatters = formatter_names.map do |formatter_name|
          Formatters
            .registry
            .fetch(formatter_name) { raise ArgumentError, "unknown formatter #{formatter_name.inspect}" }
            .new(worker_count: @worker_count, worker_number_offset: @worker_number_offset)
        end
        @formatter = Formatters::Splitter.new(formatters)
        @suite_run = SuiteRun.new

        Dir.chdir(Conductor.root)
        ENV["PARALLEL_TEST_GROUPS"] = worker_count.to_s # parallel_tests backward-compatibility
      end

      def run
        setup_signal_handlers
        build_spec_queue
        preload_application

        @formatter.print_startup_banner(worker_count: @worker_count, seed: @seed, spec_files_count: @spec_queue.size)

        start_workers
        run_event_loop
        wait_for_workers_to_exit
        @suite_run.suite_complete

        @formatter.print_summary(@suite_run, seed: @seed, success: success?)
        @formatter.print_slowest(@suite_run, @print_slowest_count) if @print_slowest_count
        Conductor::ExampleStatusPersister.persist(@suite_run.example_stats, @example_status_persistence_path) if @example_status_persistence_path
        exit_with_status
      end

      private

      def setup_signal_handlers
        %w[INT TERM].each do |signal|
          Signal.trap(signal) do
            @worker_processes.any?(&:running?) ? initiate_shutdown : Kernel.exit(1)
          end
        end
      end

      def build_spec_queue
        config_options = RSpec::Core::ConfigurationOptions.new(@rspec_args)
        # a bit of a hack, but if they want to require something explicitly, they should use either --prefork-require or --postfork-require,
        # as it is now, it messes with the preloads
        config_options.options.delete(:requires)
        if config_options.options[:files_or_directories_to_run].empty?
          config_options.options[:files_or_directories_to_run] = ["spec"]
        end
        config = RSpec::Core::Configuration.new
        debug "RSpec config options: #{config_options.inspect}"
        config_options.configure(config)
        debug "RSpec config: #{config.inspect}"
        debug "Files to run: #{config.files_to_run}"
        @spec_queue = ordered_files_to_run(config)
        @suite_run.spec_files_total = @spec_queue.size
      end

      def ordered_files_to_run(config)
        slowest_files_sorted = ExampleStatusPersister.load(@example_status_persistence_path)
                                 .select { |r| r.execution_result.run_time }
                                 .each_with_object(Hash.new { |h, k| h[k] = 0 }) { |r, h| h[ExampleStatusPersister.example_id_to_full_path(r.id)] += r.execution_result.run_time }
                                 .select { |fn, _runtime| fn }
                                 .sort_by { |_fn, runtime| -runtime }
                                 .map(&:first)

        all_files_to_run = config.files_to_run
        slowest_to_run = slowest_files_sorted & all_files_to_run
        rest_to_run = (all_files_to_run - slowest_to_run).shuffle(random: Random.new(@seed))

        debug "Running #{slowest_to_run} files first, the rest are shuffled randomly: #{rest_to_run}"
        slowest_to_run + rest_to_run
      end

      def preload_application
        if !@prefork_require
          debug "Prefork require not set, skipping..."
          return
        end

        preload = File.expand_path(@prefork_require)

        if File.exist?(preload)
          debug "Preloading #{@prefork_require}..."
          require preload
        else
          debug "#{@prefork_require} not found, skipping..."
        end

        debug "Application preloaded, autoload paths configured"
      end

      def start_workers
        @worker_processes = @worker_count.times.map { |i| spawn_worker(@worker_number_offset + i + 1) }
        @worker_processes.each { |wp| assign_work(wp) }
      end

      def run_event_loop
        until @worker_processes.select(&:running?).empty?
          if @shutdown_status == :initiated_graceful
            @shutdown_status = :shutdown_messages_sent
            @formatter.print_shutdown_banner
            @worker_processes.select(&:running?).each do |worker_process|
              worker_process.send_message({ type: :shutdown })
              cleanup_worker_process(worker_process)
            end
          end

          WorkerProcess.tick_all(@worker_processes)
          reap_workers
        end
      end

      def wait_for_workers_to_exit
        WorkerProcess.wait_all(@worker_processes)
      end

      def spawn_worker(worker_number)
        debug "Spawning worker #{worker_number}"

        worker_process = WorkerProcess.spawn(
          number: worker_number,
          test_env_number: (@first_is_1 || worker_number != 1) ? worker_number.to_s : "",
          on_message: ->(worker_process, message) { handle_worker_message(worker_process, message) },
          on_stdout: ->(string) { @formatter.handle_worker_stdout(worker_number, Util::StringUtils.convert_to_safe_utf8(string)) },
          on_stderr: ->(string) { @formatter.handle_worker_stderr(worker_number, Util::StringUtils.convert_to_safe_utf8(string)) },
          debug_io: @verbose ? $stderr : nil,
          rspec_args: @rspec_args,
          postfork_require: @postfork_require,
        )
        debug "Worker #{worker_number} started with pid #{worker_process.pid}"
        worker_process
      end

      def handle_worker_message(worker_process, message)
        debug "Worker #{worker_process.number}: #{message[:type]}"

        case message[:type].to_sym
        when :example_passed
          @suite_run.example_passed(message)
        when :example_failed
          @suite_run.example_failed(message)

          if @fail_fast_after && @suite_run.examples_failed >= @fail_fast_after
            debug "Shutting down after #{@suite_run.examples_failed} failures"
            initiate_shutdown
          end
        when :example_pending
          @suite_run.example_pending(message)
        when :example_filtered
          @suite_run.example_filtered(message)
        when :example_retried
          @formatter.print_retry_message(message) if @display_retry_backtraces
        when :spec_complete
          @suite_run.spec_file_complete
          worker_process.current_spec = nil
          assign_work(worker_process)
        when :spec_error
          @suite_run.spec_file_error(message)
          debug "Spec error details: #{message[:error_class]}:#{message[:error_message]}"
          worker_process.current_spec = nil
          assign_work(worker_process)
        when :non_example_exception
          @suite_run.non_example_exception(message)
        end
        @formatter.handle_worker_message(worker_process, message, @suite_run)
      end

      def assign_work(worker_process)
        spec_file = @spec_queue.shift

        if shutting_down? || !spec_file
          debug "No more work for worker #{worker_process.number}, sending shutdown"
          worker_process.send_message({ type: :shutdown })
          cleanup_worker_process(worker_process)
        else
          @suite_run.spec_file_assigned
          worker_process.current_spec = spec_file
          debug "Assigning #{spec_file} to worker #{worker_process.number}"
          message = { type: :worker_assigned_spec, file: spec_file }
          worker_process.send_message(message)
          @formatter.handle_worker_message(worker_process, message, @suite_run)
        end
      end

      def cleanup_worker_process(worker_process, status: :shut_down)
        worker_process.shut_down(status)
        @formatter.handle_worker_message(worker_process, { type: :worker_shut_down }, @suite_run)
      end

      def reap_workers
        dead_worker_processes = @worker_processes.select(&:running?).each_with_object([]) do |worker_process, memo|
          result, status = Process.waitpid2(worker_process.pid, Process::WNOHANG)
          memo << [worker_process, status] if result
        rescue Errno::ECHILD
        end

        dead_worker_processes.each do |worker_process, exitstatus|
          @suite_run.worker_crashed({ file: worker_process.current_spec, number: worker_process.number, status: exitstatus.exitstatus, signal: exitstatus.termsig })
          cleanup_worker_process(worker_process, status: :terminated)
          debug "Worker #{worker_process.number} exited with status #{exitstatus.exitstatus}, signal #{exitstatus.termsig}"
        end
      end

      def shutting_down?
        !@shutdown_status.nil?
      end

      def initiate_shutdown
        if @shutdown_status.nil?
          @shutdown_status = :initiated_graceful
        elsif @shutdown_status != :initiated_forced && @worker_processes.any?(&:running?)
          @shutdown_status = :initiated_forced
          Process.kill(:TERM, *@worker_processes.select(&:running?).map(&:pid))
        end
      end

      def success?
        @suite_run.success? && !shutting_down?
      end

      def exit_with_status
        Kernel.exit(success? ? 0 : 1)
      end

      def debug(message)
        return unless @verbose

        @formatter.print_debug("[conductor] #{Util::StringUtils.convert_to_safe_utf8(message)}")
      end

      def default_formatter
        return 'plain' if @verbose

        Formatters::Fancy.recommended? ? 'fancy' : 'plain'
      end
    end
  end
end
