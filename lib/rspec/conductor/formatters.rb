# frozen_string_literal: true

module RSpec
  module Conductor
    # Implementing a custom formatter:
    #
    # suppose you have a file at spec/ext/super_formatter.rb
    #
    #     module RSpec
    #       module Conductor
    #         module Formatters
    #           class Super < Base
    #             include Util::ANSI
    #
    #             def initialize(args: [], **kwargs)
    #               @message_prefix = args[0] || ''
    #             end
    #
    #             def handle_worker_message(_worker_process, message, _suite_run)
    #               public_send(message[:type], message) if respond_to?(message[:type])
    #             end
    #
    #             def example_passed(message)
    #               puts "\#{colorize("\#{@message_prefix}GREAT SUCCESS:", :green)} \#{message[:description]}"
    #             end
    #
    #             def example_failed(message)
    #               puts "\#{colorize("\#{@message_prefix}FAILURE:", :red)} \#{message[:description]}"
    #             end
    #
    #             def example_pending(message)
    #               puts "\#{colorize("\#{@message_prefix}IGNORED:", :yellow)} \#{message[:description]}"
    #             end
    #           end
    #
    #           register 'super', Super
    #         end
    #       end
    #     end
    #
    # Then run your suite with `rspec-conductor --require ./spec/ext/super_formatter.rb --formatter super:GIGA`
    module Formatters
      def self.registry
        @registry ||= {}
      end

      def self.register(name, klass)
        registry[name] = klass
      end

      def self.from_cli(cli_input, **formatter_kwargs)
        name, *args = cli_input.split(':')
        klass = registry.fetch(name) { raise ArgumentError, "unknown formatter #{name.inspect}" }
        klass.new(**formatter_kwargs, args: args)
      end
    end
  end
end

require_relative "formatters/base"
require_relative "formatters/text"
require_relative "formatters/plain"
require_relative "formatters/ci"
require_relative "formatters/fancy"
require_relative "formatters/splitter"
