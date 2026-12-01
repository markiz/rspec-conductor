module RSpec
  module Conductor
    module Formatters
      def self.registry
        @registry ||= {}
      end

      def self.register(name, klass)
        registry[name] = klass
      end
    end
  end
end

require_relative "formatters/base"
require_relative "formatters/plain"
require_relative "formatters/ci"
require_relative "formatters/fancy"
