# frozen_string_literal: true

require "prism"

module A11y
  module Lint
    # Turns parsed Ruby code into the sequence a {FileRule} walks: the
    # nodes the code renders, in source order, with a {Branches} wherever
    # the code picks one of several alternatives.
    #
    # Both pipelines use it. The caller says which Prism nodes stand for
    # an HTML element by passing a block:
    #
    #   builder = SequenceBuilder.new { |prism_node| tags[prism_node] }
    #   builder.build(method_body)
    #
    # Loops and other blocks are read straight through, as if their body
    # rendered once.
    class SequenceBuilder
      # @yieldparam prism_node [Prism::Node]
      # @yieldreturn [ErbElementNode, PhlexNode, nil] the element the
      #   Prism node renders; nil if it doesn't render one
      def initialize(&element_for)
        @element_for = element_for
      end

      # @param prism_node [Prism::Node, nil]
      # @return [Array<ErbElementNode, PhlexNode, Branches>] empty for
      #   nil, and for code that renders no elements
      def build(prism_node)
        case prism_node
        when nil then []
        when Prism::IfNode then build_if(prism_node)
        when Prism::UnlessNode then build_unless(prism_node)
        when Prism::CaseNode, Prism::CaseMatchNode then build_case(prism_node)
        else build_straight_through(prism_node)
        end
      end

      private

      # Also handles ternaries, modifier `if`s, and `elsif`: Prism nests
      # an `elsif` as another IfNode in `subsequent`, which comes back
      # here as a Branches inside the "else" alternative.
      #
      # @param if_node [Prism::IfNode]
      # @return [Array<ErbElementNode, PhlexNode, Branches>]
      def build_if(if_node)
        build_conditional(
          if_node.predicate, [if_node.statements, if_node.subsequent]
        )
      end

      # @param unless_node [Prism::UnlessNode]
      # @return [Array<ErbElementNode, PhlexNode, Branches>]
      def build_unless(unless_node)
        build_conditional(
          unless_node.predicate,
          [unless_node.statements, unless_node.else_clause]
        )
      end

      # @param case_node [Prism::CaseNode, Prism::CaseMatchNode]
      # @return [Array<ErbElementNode, PhlexNode, Branches>]
      def build_case(case_node)
        bodies = case_node.conditions.map(&:statements)
        build_conditional(
          case_node.predicate, [*bodies, case_node.else_clause]
        )
      end

      # A missing `else` arrives as a nil alternative and becomes an
      # empty one, for the path where the conditional renders nothing.
      #
      # @param predicate [Prism::Node, nil] the condition, which runs
      #   before any alternative; nil for a `case` with no subject
      # @param alternatives [Array<Prism::Node, nil>]
      # @return [Array<ErbElementNode, PhlexNode, Branches>]
      def build_conditional(predicate, alternatives)
        sequences = alternatives.map { |alternative| build(alternative) }
        return build(predicate) if sequences.all?(&:empty?)

        [*build(predicate), Branches.new(sequences)]
      end

      # @param prism_node [Prism::Node]
      # @return [Array<ErbElementNode, PhlexNode, Branches>] the node's
      #   own element, if it renders one, then everything nested in it
      def build_straight_through(prism_node)
        nested = prism_node.child_nodes.flat_map { |child| build(child) }

        [@element_for.call(prism_node), *nested].compact
      end
    end
  end
end
