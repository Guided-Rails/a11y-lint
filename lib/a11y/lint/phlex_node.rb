# frozen_string_literal: true

module A11y
  module Lint
    # Wraps a Phlex HTML tag call or helper method call
    # as a queryable node for lint rules.
    class PhlexNode
      include BlockInspection
      extend PhlexTags

      attr_reader(
        :attributes,
        :block_body_codes,
        :call_node,
        :children,
        :configuration,
        :line,
        :tag_name
      )

      # Use {.build_tag} or {.build_helper} rather than calling this
      # directly.
      #
      # @param line [Integer] 1-based line number in the source file
      # @param tag_name [String, nil] the HTML tag name; nil for a
      #   helper call
      # @param attributes [Hash{String => String, true}] the tag's
      #   HTML attributes; a value that isn't a string or symbol
      #   literal is recorded as true
      # @param call_node [CallNode, nil] the helper call; nil for a tag
      # @param children [Array<PhlexNode>] the tags nested in a tag's
      #   block
      # @param block_body_codes [Array<String>, nil] the Ruby source of
      #   each helper call inside a helper's block; nil if there are none
      # @param block_has_text_children [Boolean] whether a helper's
      #   block emits text
      # @param text_content [Boolean] whether a tag emits text
      # @param configuration [Configuration]
      # rubocop:disable Metrics/ParameterLists
      def initialize(
        line:, tag_name: nil, attributes: {},
        call_node: nil, children: [],
        block_body_codes: nil,
        block_has_text_children: false,
        text_content: false,
        configuration: Configuration.new
      )
        @tag_name = tag_name
        @attributes = attributes
        @call_node = call_node
        @line = line
        @children = children
        @block_body_codes = block_body_codes
        @block_has_text_children = block_has_text_children
        @text_content = text_content
        @configuration = configuration
      end
      # rubocop:enable Metrics/ParameterLists

      def ruby_code
        nil
      end

      def attribute?(name)
        attributes.key?(name)
      end

      def block_has_text_children?
        @block_has_text_children
      end

      def text_content?
        @text_content
      end

      # Builds the node for a Phlex HTML tag call such as
      # `a(href: "/")`.
      #
      # @param call_node [Prism::CallNode] the raw tag call. Unlike
      #   {#call_node}, this is not the {CallNode} wrapper.
      # @param children [Array<PhlexNode>] the tags nested in its block
      # @param text_content [Boolean] whether the tag emits text
      # @param configuration [Configuration]
      # @return [PhlexNode]
      def self.build_tag(
        call_node, children: [], text_content: false,
        configuration: Configuration.new
      )
        name = call_node.name.to_s
        new(
          tag_name: html_tag_name(name),
          attributes: extract_attributes(call_node),
          line: call_node.location.start_line,
          children: children,
          text_content: text_content,
          configuration: configuration
        )
      end

      # Builds the node for a non-tag method call such as
      # `link_to("Home", root_path)`.
      #
      # @param call_node [Prism::CallNode] the raw helper call; it is
      #   wrapped in a {CallNode} and exposed as {#call_node}
      # @param block_body_codes [Array<String>, nil] the Ruby source of
      #   each helper call inside its block; nil if there are none
      # @param block_has_text_children [Boolean] whether its block
      #   emits text
      # @param configuration [Configuration]
      # @return [PhlexNode]
      def self.build_helper(
        call_node,
        block_body_codes: nil,
        block_has_text_children: false,
        configuration: Configuration.new
      )
        new(
          call_node: CallNode.new(call_node),
          line: call_node.location.start_line,
          block_body_codes: block_body_codes,
          block_has_text_children: block_has_text_children,
          configuration: configuration
        )
      end

      # Resolves a Phlex tag call's `class:` kwarg to a list of class names.
      # Intentionally narrow: only matches a literal `Prism::StringNode`.
      # Misses array form (`class: ["sr-only", other]`), interpolation
      # (`class: "sr-only #{foo}"`), helper-wrapped (`class: cn("sr-only")`),
      # and computed values (`class: some_method`). Wrapper-class config
      # (`inaccessible_wrapper_classes`, `accessible_wrapper_classes`)
      # therefore only matches authors who write a single static literal.
      #
      # @param call_node [Prism::CallNode]
      # @return [Array<String>] empty if there is no literal `class:`
      def self.kwarg_class_values(call_node)
        return [] unless call_node.arguments

        value = kwarg_nodes(call_node).find do |elem|
          kwarg_key(elem.key) == "class"
        end&.value

        value.is_a?(Prism::StringNode) ? value.unescaped.split : []
      end

      # @param call_node [Prism::CallNode]
      # @return [Hash{String => String, true}] the call's keyword
      #   arguments as HTML attributes; see {.kwarg_value}
      def self.extract_attributes(call_node)
        return {} unless call_node.arguments

        kwarg_nodes(call_node).each_with_object({}) do |elem, h|
          key = kwarg_key(elem.key)
          next unless key

          if elem.value.is_a?(Prism::HashNode)
            flatten_nested_hash(key, elem.value, h)
          else
            h[key] = kwarg_value(elem.value)
          end
        end
      end

      # Mirrors Phlex's render-time flattening of nested kwarg hashes
      # (e.g. `aria: { label: "x" }` -> `aria-label="x"`). Inner key
      # underscores become dashes the same way Phlex/Rails do.
      #
      # @param prefix [String] the attribute name so far, e.g. `"aria"`
      # @param hash_node [Prism::HashNode]
      # @param attrs [Hash{String => String, true}] the attributes
      #   hash to add to; mutated in place
      # @return [void]
      def self.flatten_nested_hash(prefix, hash_node, attrs)
        hash_node.elements.each do |inner|
          next unless inner.is_a?(Prism::AssocNode)
          next unless (inner_key = kwarg_key(inner.key))

          full_key = "#{prefix}-#{inner_key.tr("_", "-")}"

          if inner.value.is_a?(Prism::HashNode)
            flatten_nested_hash(full_key, inner.value, attrs)
          else
            attrs[full_key] = kwarg_value(inner.value)
          end
        end
      end

      # @param call_node [Prism::CallNode] a call that has arguments
      # @return [Array<Prism::AssocNode>] its `key: value` keyword
      #   arguments, skipping `**splat`s
      def self.kwarg_nodes(call_node)
        args = call_node.arguments.arguments
        args.select { |a| a.is_a?(Prism::KeywordHashNode) }
            .flat_map { |a| a.elements.select { |e| e.is_a?(Prism::AssocNode) } }
      end

      # @param key_node [Prism::Node]
      # @return [String, nil] the key's name; nil if it isn't a symbol
      #   or string literal
      def self.kwarg_key(key_node)
        case key_node
        when Prism::SymbolNode then key_node.value
        when Prism::StringNode then key_node.unescaped
        end
      end

      # @param value_node [Prism::Node]
      # @return [String, true] the value of a string or symbol literal;
      #   true for anything else, since the attribute is present but its
      #   value isn't statically known
      def self.kwarg_value(value_node)
        case value_node
        when Prism::StringNode then value_node.unescaped
        when Prism::SymbolNode then value_node.value
        else true
        end
      end

      private_class_method(
        :extract_attributes,
        :flatten_nested_hash,
        :kwarg_key,
        :kwarg_nodes,
        :kwarg_value
      )
    end
  end
end
