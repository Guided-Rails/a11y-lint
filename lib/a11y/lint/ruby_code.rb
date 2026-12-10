# frozen_string_literal: true

require "prism"

module A11y
  module Lint
    # Represents a Ruby code string extracted from a template.
    # Parses the code with Prism and exposes the outermost method call
    # as a CallNode, either receiverless or with any receiver.
    class RubyCode
      # @param code [String, nil] unparsed Ruby source, usually a single
      #   helper call such as the text between `<%=` and `%>` in an ERB
      #   tag (`link_to "Home", root_path`). May span multiple lines. A
      #   block opener arrives without its `end` (`link_to root_path do`).
      def initialize(code)
        @code = code
      end

      # The outermost receiverless method call in the code.
      #
      #   code                         returns
      #   ---------------------------  -------
      #   link_to "Home", root_path    link_to
      #   title                        title
      #   f.input :email               f
      #   t("x").html_safe             t
      #   @user.name                   nil
      #   "hi"                         nil
      #
      # @return [CallNode, nil] nil if the code has no such call
      def receiverless_call_node
        return @receiverless_call_node if defined?(@receiverless_call_node)

        @receiverless_call_node = parse_receiverless_call
      end

      # The outermost method call regardless of receiver (e.g. matches
      # `form.input(...)`). Used by rules that target method calls on a
      # builder object.
      #
      #   code                         returns
      #   ---------------------------  ---------
      #   link_to "Home", root_path    link_to
      #   title                        title
      #   f.input :email               input
      #   t("x").html_safe             html_safe
      #   @user.name                   name
      #   "hi"                         nil
      #
      # @return [CallNode, nil] nil if the code has no method call
      def outermost_call_node
        return @outermost_call_node if defined?(@outermost_call_node)

        @outermost_call_node = parse_outermost_call
      end

      private

      attr_reader(:code)

      # Parses the code string into a Prism AST and wraps the first
      # receiverless method call.
      #
      # @return [CallNode, nil] nil if the code is empty, invalid, or
      #   contains no such call (e.g. a plain variable or literal)
      def parse_receiverless_call
        CallNode.new(receiverless_prism_node) if receiverless_prism_node
      end

      # Parses the code string into a Prism AST and wraps the first
      # method call, with or without a receiver.
      #
      # @return [CallNode, nil] nil if the code is empty, invalid, or
      #   contains no method call
      def parse_outermost_call
        CallNode.new(outermost_prism_node) if outermost_prism_node
      end

      # @return [Prism::CallNode, nil] the first receiverless call in
      #   the AST, or nil if the code isn't parseable or has none
      def receiverless_prism_node
        return @receiverless_prism_node if defined?(@receiverless_prism_node)

        @receiverless_prism_node =
          (find_receiverless_call(prism_parse_result.value) if parseable?)
      end

      # @return [Prism::CallNode, nil] the first call in the AST, or
      #   nil if the code isn't parseable or has none
      def outermost_prism_node
        return @outermost_prism_node if defined?(@outermost_prism_node)

        @outermost_prism_node =
          (find_outermost_call(prism_parse_result.value) if parseable?)
      end

      # Whether there is code to parse and Prism parsed it without
      # syntax errors.
      #
      # @return [Boolean]
      def parseable?
        !code.nil? && !code.empty? && prism_parse_result.success?
      end

      # Walks the Prism AST to find the first method call (with or
      # without a receiver). Used to detect calls like `form.input(...)`.
      #
      # @param node [Prism::Node]
      # @return [Prism::CallNode, nil]
      def find_outermost_call(node)
        return node if node.is_a?(Prism::CallNode)

        node.child_nodes.compact.each do |child|
          found = find_outermost_call(child)
          return found if found
        end
        nil
      end

      # Walks the Prism AST to find the first method call without a
      # receiver (e.g. `link_to(...)` rather than `obj.link_to(...)`).
      # Rails helper calls in templates are always receiverless.
      #
      # @param node [Prism::Node]
      # @return [Prism::CallNode, nil]
      def find_receiverless_call(node)
        return node if node.is_a?(Prism::CallNode) && node.receiver.nil?

        node.child_nodes.compact.each do |child|
          found = find_receiverless_call(child)
          return found if found
        end
        nil
      end

      # Prism.parse returns a Prism::ParseResult which contains the
      # AST (via .value) and whether the parse succeeded (via .success?).
      # The AST is always present since Prism does error-tolerant parsing.
      #
      # @return [Prism::ParseResult]
      def prism_parse_result
        @prism_parse_result ||= Prism.parse(source)
      end

      # ERB block forms end with ` do` (e.g. `link_to("#") do`)
      # which isn't valid Ruby on its own. Appending `\nend` makes it
      # parseable and gives the resulting CallNode a `.block` attribute.
      #
      # @return [String]
      def source
        if code.match?(/\s+do\s*\z/)
          "#{code}\nend"
        else
          code
        end
      end
    end
  end
end
