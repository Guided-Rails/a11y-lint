# frozen_string_literal: true

require "test_helper"

module A11y
  module Lint
    class TestSequenceBuilder < Minitest::Test
      def test_calls_in_source_order
        sequence = build_sequence(<<~RUBY)
          one
          two
        RUBY

        assert_equal(%i[one two], sequence)
      end

      def test_nil_builds_an_empty_sequence
        builder = SequenceBuilder.new { |prism_node| prism_node }

        assert_empty(builder.build(nil))
      end

      def test_block_contents_follow_the_call_that_owns_the_block
        sequence = build_sequence(<<~RUBY)
          outer do
            inner
          end
          after
        RUBY

        assert_equal(%i[outer inner after], sequence)
      end

      def test_if_else_becomes_branches
        sequence = build_sequence(<<~RUBY)
          before
          if condition?
            one
          else
            two
          end
          after
        RUBY

        assert_equal(
          [:before, :condition?, [[:one], [:two]], :after], sequence
        )
      end

      def test_if_without_else_has_an_empty_alternative
        sequence = build_sequence(<<~RUBY)
          if condition?
            one
          end
        RUBY

        assert_equal([:condition?, [[:one], []]], sequence)
      end

      def test_modifier_if_has_an_empty_alternative
        sequence = build_sequence("one if condition?")

        assert_equal([:condition?, [[:one], []]], sequence)
      end

      def test_ternary_becomes_branches
        sequence = build_sequence("condition? ? one : two")

        assert_equal([:condition?, [[:one], [:two]]], sequence)
      end

      def test_elsif_nests_branches_in_the_else_alternative
        sequence = build_sequence(<<~RUBY)
          if first?
            one
          elsif second?
            two
          else
            three
          end
        RUBY

        assert_equal(
          [:first?, [[:one], [:second?, [[:two], [:three]]]]], sequence
        )
      end

      def test_unless_else_becomes_branches
        sequence = build_sequence(<<~RUBY)
          unless condition?
            one
          else
            two
          end
        RUBY

        assert_equal([:condition?, [[:one], [:two]]], sequence)
      end

      def test_case_has_an_alternative_per_when_and_one_for_else
        sequence = build_sequence(<<~RUBY)
          case subject
          when 1 then one
          when 2 then two
          else three
          end
        RUBY

        assert_equal([:subject, [[:one], [:two], [:three]]], sequence)
      end

      def test_case_without_else_has_an_empty_alternative
        sequence = build_sequence(<<~RUBY)
          case subject
          when 1 then one
          end
        RUBY

        assert_equal([:subject, [[:one], []]], sequence)
      end

      def test_pattern_matching_case_becomes_branches
        sequence = build_sequence(<<~RUBY)
          case subject
          in Integer then one
          in String then two
          end
        RUBY

        assert_equal([:subject, [[:one], [:two], []]], sequence)
      end

      def test_conditional_that_renders_nothing_leaves_no_branches
        sequence = build_sequence(<<~RUBY)
          if condition?
            1 + 1
          end
          after
        RUBY

        assert_equal(%i[condition? after], sequence)
      end

      def test_nodes_the_block_returns_nil_for_are_left_out
        builder = SequenceBuilder.new do |prism_node|
          prism_node.name if call_named?(prism_node, :keep)
        end

        sequence = builder.build(Prism.parse("skip; keep; skip").value)

        assert_equal([:keep], sequence)
      end

      private

      # Builds a sequence in which every receiverless call stands for an
      # element, named after the call. Branches are shown as nested
      # arrays so a whole sequence can be compared at once.
      def build_sequence(ruby)
        builder = SequenceBuilder.new do |prism_node|
          prism_node.name if call_named?(prism_node)
        end

        simplify(builder.build(Prism.parse(ruby).value))
      end

      def call_named?(prism_node, name = nil)
        return false unless prism_node.is_a?(Prism::CallNode)
        return false unless prism_node.receiver.nil?

        name.nil? || prism_node.name == name
      end

      def simplify(sequence)
        sequence.map do |item|
          next item unless item.is_a?(Branches)

          item.alternatives.map { |alternative| simplify(alternative) }
        end
      end
    end
  end
end
