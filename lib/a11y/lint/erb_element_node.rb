# frozen_string_literal: true

module A11y
  module Lint
    # Wraps a Nokogiri HTML element from an ERB template
    # as a queryable node for lint rules.
    class ErbElementNode
      attr_reader :line, :configuration

      # @param nokogiri_node [Nokogiri::XML::Element]
      # @param line [Integer] 1-based line number in the template
      # @param configuration [Configuration]
      def initialize(
        nokogiri_node:, line:, configuration: Configuration.new
      )
        @nokogiri_node = nokogiri_node
        @line = line
        @configuration = configuration
      end

      # @return [String] the lowercase HTML tag name, e.g. `"img"`
      def tag_name
        @nokogiri_node.name
      end

      # @param name [String] attribute name, e.g. `"aria-label"`
      # @return [Boolean]
      def attribute?(name)
        attributes.key?(name)
      end

      # @return [Hash{String => String}] attribute values by name
      def attributes
        @attributes ||=
          @nokogiri_node
          .attributes
          .transform_values(&:value)
      end

      # @return [nil] an HTML element is never a Ruby method call
      def call_node
        nil
      end

      # @return [nil] an HTML element has no Ruby code
      def ruby_code
        nil
      end

      # @return [nil] an HTML element is never a helper block
      def block_body_codes
        nil
      end

      # @return [Boolean] always false; an HTML element is never a
      #   helper block
      def block_has_text_children?
        false
      end

      # Whether the element or any descendant holds visible text or an
      # ERB output tag, ignoring subtrees inside a configured
      # hidden-wrapper class.
      #
      # @return [Boolean]
      def text_content?
        return false if inaccessible_wrapper?(@nokogiri_node)

        visible_text_or_output?(@nokogiri_node)
      end

      # The direct element children. Excludes elements whose class
      # attribute matches a configured hidden-wrapper class, since
      # CSS-hidden subtrees do not contribute to the accessible name.
      #
      # @return [Array<ErbElementNode>]
      def children
        @nokogiri_node.element_children.filter_map do |child|
          next if inaccessible_wrapper?(child)

          ErbElementNode.new(
            nokogiri_node: child, line: child.line,
            configuration: configuration
          )
        end
      end

      private

      def visible_text_or_output?(node)
        return false if inaccessible_wrapper?(node)
        return true if own_text_or_marker?(node)

        node.element_children.any? { |c| visible_text_or_output?(c) }
      end

      def own_text_or_marker?(node)
        node.children.any? do |c|
          next false unless c.text?

          content = c.content
          content.include?(ErbRunner::ERB_OUTPUT_MARKER) ||
            !content.strip.empty?
        end
      end

      def inaccessible_wrapper?(node)
        classes = configuration.inaccessible_wrapper_classes
        return false if classes.empty?

        node_classes(node).any? { |klass| classes.include?(klass) }
      end

      def node_classes(node)
        return [] unless node.respond_to?(:attributes)

        value = node.attributes["class"]&.value
        value.is_a?(String) ? value.split : []
      end
    end
  end
end
