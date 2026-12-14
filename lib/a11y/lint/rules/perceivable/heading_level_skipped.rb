# frozen_string_literal: true

module A11y
  module Lint
    module Rules
      # Checks that headings don't skip a level on the way down, such as
      # an <h2> followed by an <h4> (WCAG 1.3.1).
      #
      # Only looks within one scope (see {FileRule}). A scope's first
      # heading is never reported, since the heading above it lives in
      # another file. Moving back up any number of levels is fine.
      #
      # Where the template branches, the rule gives the benefit of the
      # doubt: a heading is reported only if it skips a level whichever
      # alternatives were rendered before it.
      class HeadingLevelSkipped < FileRule
        HEADING_TAG = /\Ah([1-6])\z/

        # Stands for "no heading yet" in a list of previous levels.
        NO_HEADING = nil

        def check
          scopes.each { |scope| check_sequence(scope, [NO_HEADING]) }
        end

        private

        # Walks a sequence, carrying along the levels the next heading
        # could be following. That is one level after a heading, and one
        # per alternative after a {Branches}.
        #
        # @param sequence [Array<ErbElementNode, PhlexNode, Branches>]
        # @param previous_levels [Array<Integer, nil>] the levels the
        #   sequence's first heading could be following; {NO_HEADING} for
        #   a path with no heading yet
        # @return [Array<Integer, nil>] the levels a heading after the
        #   sequence could be following
        def check_sequence(sequence, previous_levels)
          sequence.reduce(previous_levels) do |levels, item|
            if item.is_a?(Branches)
              levels_after_branches(item, levels)
            elsif (level = heading_level(item))
              check_heading(item, level, levels)
              [level]
            else
              levels
            end
          end
        end

        # @param branches [Branches]
        # @param previous_levels [Array<Integer, nil>]
        # @return [Array<Integer, nil>] where each alternative ends up.
        #   An alternative with no headings leaves the levels as they
        #   were.
        def levels_after_branches(branches, previous_levels)
          branches.alternatives.flat_map do |alternative|
            check_sequence(alternative, previous_levels)
          end.uniq
        end

        # @param node [ErbElementNode, PhlexNode] a heading
        # @param level [Integer] its level, 1 to 6
        # @param previous_levels [Array<Integer, nil>]
        # @return [void]
        def check_heading(node, level, previous_levels)
          return unless skips_from_every?(previous_levels, level)

          add_offense(node, offense_message(level, previous_levels.max))
        end

        # @param previous_levels [Array<Integer, nil>]
        # @param level [Integer]
        # @return [Boolean] false if any path has no heading yet, or has
        #   a previous heading this one can validly follow
        def skips_from_every?(previous_levels, level)
          previous_levels.all? do |previous|
            previous != NO_HEADING && level > previous + 1
          end
        end

        # @param node [ErbElementNode, PhlexNode]
        # @return [Integer, nil] nil unless the node is an <h1> to <h6>
        def heading_level(node)
          HEADING_TAG.match(node.tag_name.to_s)&.then { |m| m[1].to_i }
        end

        # @param level [Integer] the reported heading's level
        # @param previous_level [Integer] the deepest level it could be
        #   following
        # @return [String]
        def offense_message(level, previous_level)
          problem = "<h#{level}> skips a heading level"
          context = "the previous heading is <h#{previous_level}>"

          "#{problem}, #{context} (WCAG 1.3.1)"
        end
      end
    end
  end
end
