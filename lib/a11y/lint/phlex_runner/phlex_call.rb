# frozen_string_literal: true

require "prism"

module A11y
  module Lint
    class PhlexRunner
      # Wraps a `Prism::CallNode` with the predicates and block accessors
      # PhlexRunner uses to classify and traverse Phlex view code:
      # tag vs helper, block form (`do...end`, `&block`, none),
      # first positional arg, class values.
      class PhlexCall
        # Phlex tag/helper calls are always receiverless; a call like
        # `helpers.image_tag(...)` has a receiver and is skipped.
        #
        # @param node [Prism::Node]
        # @return [PhlexCall, nil] nil unless the node is a receiverless
        #   method call
        def self.wrap(node)
          return unless node.is_a?(Prism::CallNode) && node.receiver.nil?

          new(node)
        end

        # @param call_node [Prism::CallNode]
        def initialize(call_node)
          @call_node = call_node
        end

        # @return [Prism::CallNode] the wrapped Prism node
        attr_reader(:call_node)

        # @return [String] the called method's name, e.g. `"div"`
        def name
          call_node.name.to_s
        end

        # @return [Integer] 1-based line number the call starts on
        def line
          call_node.location.start_line
        end

        def tag?
          PhlexNode.html_tag?(name)
        end

        def helper?
          !tag?
        end

        # @return [Prism::BlockNode, Prism::BlockArgumentNode, nil] a
        #   literal block, a forwarded `&block`, or nil without either
        def block
          call_node.block
        end

        # The literal `do...end` / `{ }` block, if the call has one.
        #
        # @return [Prism::BlockNode, nil] nil for `&block` forwards and
        #   calls without a block
        def block_node
          block.is_a?(Prism::BlockNode) ? block : nil
        end

        # `tag(&block)` defers content to the caller; we can't see what
        # they emit, so trust the wrapper rather than report a false
        # positive.
        #
        # @return [Boolean]
        def forwarded_block?
          block.is_a?(Prism::BlockArgumentNode)
        end

        # @param children [Array<PhlexNode>] the tags already collected
        #   from the block
        # @param accessible_wrapper [Boolean] whether this tag has a
        #   configured accessible-wrapper class
        # @return [Boolean] whether the literal block emits text
        def block_has_text?(children = [], accessible_wrapper: false)
          BlockTextScanner.scan(block_node, children:, accessible_wrapper:)
        end

        # Phlex's tag API emits the first positional argument as text
        # content (`a("Click me", href: "/x")` is equivalent to
        # `a(href: "/x") { "Click me" }`).
        #
        # @return [Boolean]
        def arg_has_text?
          arg = first_positional_arg
          return false if arg.nil?

          BlockTextScanner.text_emitting?(arg)
        end

        # @return [Prism::Node, nil] nil if the call has only keyword
        #   and block arguments, or none
        def first_positional_arg
          return nil unless call_node.arguments

          call_node.arguments.arguments.find do |arg|
            !arg.is_a?(Prism::KeywordHashNode) &&
              !arg.is_a?(Prism::BlockArgumentNode)
          end
        end

        # @return [Array<String>] the class names in a literal `class:`
        #   keyword; see {PhlexNode.kwarg_class_values}
        def class_values
          PhlexNode.kwarg_class_values(call_node)
        end
      end
    end
  end
end
