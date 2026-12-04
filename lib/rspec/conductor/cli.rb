# frozen_string_literal: true

require "optparse"

module RSpec
  module Conductor
    class CLI
      DEFAULTS = {
        require: [],
        workers: Conductor.default_worker_count,
        offset: 0,
        first_is_1: Conductor.default_first_is_1?,
        seed: nil,
        no_shuffle: false,
        fail_fast_after: nil,
        formatters: [],
        verbose: false,
        display_retry_backtraces: false,
        prefork_require: 'config/application.rb',
        postfork_require: :spec_helper,
        print_slowest_count: nil,
        example_status_persistence_path: Conductor.default_example_status_persistence_path,
      }.freeze

      def self.run(argv)
        new(argv).run
      end

      def initialize(argv)
        @argv = argv
        @conductor_options = DEFAULTS.dup
        @rspec_args = []
      end

      def run
        parse_arguments

        $stdout.sync = true
        disabling_stdin_echo { start_server }
      end

      private

      def parse_arguments
        separator_index = @argv.index("--")

        if separator_index
          conductor_args = @argv[0...separator_index]
          @rspec_args = @argv[(separator_index + 1)..]
        else
          conductor_args = @argv
          @rspec_args = []
        end

        parse_conductor_options(conductor_args)
        @rspec_args.prepend(*conductor_args) # can use spec paths as positional arguments before -- for convenience
      end

      def parse_conductor_options(args)
        OptionParser.new do |opts|
          opts.banner = "Usage: rspec-conductor [options] -- [rspec options]"

          opts.on("-r", "--require FILENAME", String, "Require file before starting (use this to preload adapters/extensions to rspec-conductor itself)") do |filename|
            @conductor_options[:require] << filename
          end

          opts.on("-w", "--workers NUM", Integer, "Number of workers (default: #{DEFAULTS[:workers]})") do |n|
            @conductor_options[:workers] = n
          end

          opts.on("-o", "--offset NUM", Integer, "Worker number offset, if you need to run multiple conductors in parallel (default: 0)") do |n|
            @conductor_options[:offset] = n
          end

          opts.on("--prefork-require FILENAME", String, "Require this file before forking (default: config/application.rb)") do |f|
            @conductor_options[:prefork_require] = f
          end

          opts.on("--no-prefork-require", "Do not preload config/application.rb") do
            @conductor_options[:prefork_require] = nil
          end

          opts.on("--postfork-require FILENAME", String, "Require this file after forking (default: either rails_helper.rb or spec_helper.rb, whichever is present)") do |f|
            @conductor_options[:postfork_require] = f
          end

          opts.on("--no-postfork-require", "Do not load anything post-fork") do
            @conductor_options[:postfork_require] = nil
          end

          opts.on("--first-is-1", 'ENV["TEST_ENV_NUMBER"] for the worker 1 is "1" rather than ""') do
            @conductor_options[:first_is_1] = true
          end

          opts.on("-s", "--seed NUM", Integer, "Randomization seed") do |n|
            @conductor_options[:seed] = n
          end

          opts.on("--no-shuffle", "Disable spec shuffling") do
            @conductor_options[:no_shuffle] = true
          end

          opts.on("--fail-fast-after NUM", Integer, "Fail the run after a certain number of failed specs") do |n|
            @conductor_options[:fail_fast_after] = n
          end

          opts.on("--formatter FORMATTER", String, "Use a certain formatter") do |f|
            @conductor_options[:formatters] << f
          end

          opts.on("--display-retry-backtraces", "Display retried exception backtraces") do
            @conductor_options[:display_retry_backtraces] = true
          end

          opts.on("--print-slowest COUNT", Integer, "Print slowest specs with their execution times") do |n|
            @conductor_options[:print_slowest_count] = n
          end

          opts.on("--example-status-persistence FILENAME", String, "Persist example statuses to a given file (same as rspec config.example_status_persistence_file_path)") do |filename|
            @conductor_options[:example_status_persistence_path] = filename
          end

          opts.on("--example-status-persistence-path FILENAME", String, "(DEPRECATED) Same as --example-status-persistence") do |filename|
            warn "[DEPRECATION] --example-status-persistence-path command line option is deprecated and will be removed in future releases, please replace with --example-status-persistence"
            @conductor_options[:example_status_persistence_path] = filename
          end

          opts.on("--verbose", "Enable debug output") do
            @conductor_options[:verbose] = true
          end

          opts.on("-h", "--help", "Show this help") do
            puts opts
            Kernel.exit
          end
        end.parse!(args)
      end

      def start_server
        @conductor_options[:require].each { |fn| require fn }

        Server.new(
          worker_count: @conductor_options[:workers],
          worker_number_offset: @conductor_options[:offset],
          prefork_require: @conductor_options[:prefork_require],
          postfork_require: @conductor_options[:postfork_require],
          first_is_1: @conductor_options[:first_is_1],
          seed: @conductor_options[:seed],
          no_shuffle: @conductor_options[:no_shuffle],
          fail_fast_after: @conductor_options[:fail_fast_after],
          rspec_args: @rspec_args,
          formatters: @conductor_options[:formatters],
          display_retry_backtraces: @conductor_options[:display_retry_backtraces],
          print_slowest_count: @conductor_options[:print_slowest_count],
          example_status_persistence_path: @conductor_options[:example_status_persistence_path],
          verbose: @conductor_options[:verbose],
        ).run
      end

      def disabling_stdin_echo
        $stdin.tty? ? $stdin.noecho { yield } : yield
      end
    end
  end
end
