# frozen_string_literal: true

module RSpec
  module Conductor
    module Formatters
      class Splitter
        def initialize(formatters)
          @formatters = formatters
        end

        private

        def method_missing(method, *args, **kwargs, &block)
          @formatters.each do |f|
            if kwargs.empty? # ruby2.6 compat
              f.public_send(method, *args, &block)
            else
              f.public_send(method, *args, **kwargs, &block)
            end
          end
        end

        def respond_to_missing?(method, *args)
          @formatters.all? { |f| f.respond_to?(method, *args) }
        end
      end
    end
  end
end
