# frozen_string_literal: true

module A11y
  module Lint
    # Base class for per-node accessibility lint rules.
    class NodeRule
      # @param node [ErbElementNode, ErbOutputNode, PhlexNode]
      # @return [String, nil] the offense message, or nil if the node
      #   passes
      def self.check(node)
        new(node).check
      end

      # @return [String] the class name without its namespace, e.g.
      #   `"ImgMissingAlt"`
      def self.rule_name
        name.split("::").last
      end

      # @param node [ErbElementNode, ErbOutputNode, PhlexNode]
      def initialize(node)
        @node = node
      end

      # Subclasses implement this.
      #
      # @return [String, nil] the offense message, or nil if the node
      #   passes
      def check
        raise NotImplementedError
      end

      private

      attr_reader(:node)
    end
  end
end
