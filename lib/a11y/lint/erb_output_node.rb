# frozen_string_literal: true

module A11y
  module Lint
    # Wraps an extracted ERB output tag (<%= ... %>)
    # as a queryable node for lint rules.
    class ErbOutputNode
      include BlockInspection

      attr_reader(:block_body_codes, :line, :ruby_code)

      # @param ruby_code [String] the Ruby source between `<%=` and `%>`
      # @param line [Integer] 1-based line number in the template
      # @param block_body_codes [Array<String>, nil] the Ruby source of
      #   each output tag inside this tag's `do ... end` block; nil if
      #   it doesn't open a block
      # @param block_has_text_children [Boolean] whether the block
      #   contains text other than output tags
      def initialize(
        ruby_code:, line:,
        block_body_codes: nil, block_has_text_children: false
      )
        @ruby_code = ruby_code
        @line = line
        @block_body_codes = block_body_codes
        @block_has_text_children = block_has_text_children
      end

      # @return [nil] an output tag is not an HTML element
      def tag_name
        nil
      end

      # @param name [String]
      # @return [Boolean] always false; see {#attributes}
      def attribute?(name)
        attributes.key?(name)
      end

      # @return [Hash] always empty; an output tag has no HTML attributes
      def attributes
        {}
      end

      # @return [CallNode, nil] the outermost receiverless call in the
      #   tag's Ruby code, or nil if it has none
      def call_node
        return @call_node if defined?(@call_node)

        @call_node = RubyCode.new(ruby_code).receiverless_call_node
      end

      def block_has_text_children?
        @block_has_text_children
      end

      # @return [Array] always empty; an output tag has no child elements
      def children
        []
      end
    end
  end
end
