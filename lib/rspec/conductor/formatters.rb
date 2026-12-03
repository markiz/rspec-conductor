module RSpec
  module Conductor
    # Implementing a custom formatter:
    #
    # suppose you have a file at spec/ext/super_formatter.rb
    #
    #     module RSpec
    #       module Conductor
    #         module Formatters
    #           class Super < Plain
    #             def example_passed(message)
    #               puts "#{colorize("GREAT SUCCESS:", :green)} #{message[:description]}"
    #             end
    #
    #             def example_failed(message)
    #               puts "#{colorize("TERRIBLE:", :red)} #{message[:description]}"
    #             end
    #
    #             def example_pending
    #               puts "#{colorize("IGNORED:", :yellow)} #{message[:description]}"
    #             end
    #           end
    #
    #           register 'super', Super
    #         end
    #       end
    #     end
    #
    # Then run your suite with `rspec-conductor --require ./spec/ext/super_formatter.rb --formatter super`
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
