# frozen_string_literal: true

module RSpec
  module Conductor
    module Formatters
      class Splitter
        def initialize(formatters)
          @formatters = formatters
        end

        def method_missing(method, *args, **kwargs, &block)
          @formatters.each { |f| f.public_send(method, *args, **kwargs, &block) }
        end

        def respond_to_missing?(method, *args)
          @formatters.all? { |f| f.respond_to_missing?(method, *args) }
        end
      end
    end
  end
end
