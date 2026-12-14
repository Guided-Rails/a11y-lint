# frozen_string_literal: true

module A11y
  module Lint
    # Base class for accessibility lint rules that need to see a whole
    # file at once, rather than one node at a time like {NodeRule}.
    #
    # A file rule is given the file's scopes. A scope is a sequence: the
    # HTML elements a stretch of template renders, in document order,
    # with a {Branches} wherever the template branches. An ERB template
    # is one scope. A Phlex view has one scope per method, because each
    # method renders its own fragment, like a partial.
    #
    # Subclasses implement {#check} and call {#add_offense}.
    class FileRule
      # @param scopes [Array<Array<ErbElementNode, PhlexNode, Branches>>]
      # @param filename [String] the name to report offenses under
      # @return [Array<Offense>] empty if the file passes
      def self.check(scopes, filename:)
        rule = new(scopes, filename: filename)
        rule.check
        rule.offenses
      end

      # @return [String] the class name without its namespace, e.g.
      #   `"HeadingLevelSkipped"`
      def self.rule_name
        name.split("::").last
      end

      # @return [Array<Offense>]
      attr_reader(:offenses)

      # @param scopes [Array<Array<ErbElementNode, PhlexNode, Branches>>]
      # @param filename [String] the name to report offenses under
      def initialize(scopes, filename:)
        @scopes = scopes
        @filename = filename
        @offenses = []
      end

      # Subclasses implement this, calling {#add_offense} for each
      # problem they find.
      #
      # @return [void]
      def check
        raise NotImplementedError
      end

      private

      attr_reader(:scopes)

      # @param node [ErbElementNode, PhlexNode] the node to report; the
      #   offense is reported on its line
      # @param message [String]
      # @return [void]
      def add_offense(node, message)
        @offenses << Offense.new(
          rule: self.class.rule_name,
          filename: @filename,
          line: node.line,
          message: message
        )
      end
    end
  end
end
