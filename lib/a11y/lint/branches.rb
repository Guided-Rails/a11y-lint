# frozen_string_literal: true

module A11y
  module Lint
    # A point in a template where only one of several alternatives is
    # rendered: an `if`/`else`, an `unless`, a `case`, or a ternary.
    #
    # File-level rules get one of these wherever a template branches, so
    # they can check each alternative on its own instead of reading the
    # alternatives as if they were rendered one after another.
    class Branches
      # Each alternative is a sequence: the nodes it renders in document
      # order, with a nested {Branches} wherever it branches again. A
      # conditional with no `else` has an empty alternative, for the case
      # where nothing is rendered.
      #
      # @return [Array<Array<ErbElementNode, PhlexNode, Branches>>]
      attr_reader(:alternatives)

      # @param alternatives [Array<Array<ErbElementNode, PhlexNode,
      #   Branches>>]
      def initialize(alternatives)
        @alternatives = alternatives
      end
    end
  end
end
