# frozen_string_literal: true

require "prism"
require_relative "phlex_runner/block_text_scanner"
require_relative "phlex_runner/phlex_call"

module A11y
  module Lint
    # Parses Phlex view classes and checks them
    # against accessibility rules.
    class PhlexRunner
      PHLEX_PATTERN = /\bdef\s+view_template\b/

      # @param rules [Array<Class<NodeRule>, Class<FileRule>>, nil] the
      #   rule classes to check; defaults to the configuration's enabled
      #   rules
      # @param configuration [Configuration]
      def initialize(rules = nil, configuration: Configuration.new)
        rules ||= configuration.enabled_rules
        @file_rules, @rules = rules.partition { |rule| rule < FileRule }
        @configuration = configuration
      end

      # @param source [String] the Ruby file's source
      # @param filename [String] the name to report offenses under
      # @return [Array<Offense>] empty if the file isn't a Phlex view
      #   (it has no `def view_template`)
      def run(source, filename:)
        return [] unless source.match?(PHLEX_PATTERN)

        @source = source
        @filename = filename
        @offenses = []
        @tag_nodes = {}.compare_by_identity

        program = Prism.parse(source).value
        walk(program)
        check_file_rules(program)
        @offenses
      end

      private

      # `rules` holds the per-node rules.
      attr_reader :rules, :file_rules, :configuration

      # Each method is its own scope: see {FileRule}.
      #
      # @param program [Prism::ProgramNode] the whole parsed file
      # @return [void]
      def check_file_rules(program)
        return if file_rules.empty?

        builder = SequenceBuilder.new { |prism_node| @tag_nodes[prism_node] }
        scopes = method_definitions(program).map do |definition|
          builder.build(definition.body)
        end
        file_rules.each do |rule_class|
          @offenses.concat(rule_class.check(scopes, filename: @filename))
        end
      end

      # @param node [Prism::Node]
      # @return [Array<Prism::DefNode>] every method defined under the
      #   node, in source order
      def method_definitions(node)
        return [node] if node.is_a?(Prism::DefNode)

        node.child_nodes.compact.flat_map { |c| method_definitions(c) }
      end

      # Builds the node for a tag call and remembers which call it came
      # from, so {#check_file_rules} can reuse the node instead of
      # building a second one.
      #
      # @param call [PhlexCall] an HTML tag call
      # @param children [Array<PhlexNode>] the tags nested in its block
      # @param text_content [Boolean] whether the tag emits text
      # @return [PhlexNode]
      def build_tag_node(call, children:, text_content:)
        @tag_nodes[call.call_node] = PhlexNode.build_tag(
          call.call_node,
          children: children,
          text_content: text_content,
          configuration: configuration
        )
      end

      # Checks every receiverless call in the subtree.
      #
      # @param node [Prism::Node]
      # @return [void]
      def walk(node)
        if (call = PhlexCall.wrap(node))
          process_call(call)
        else
          node.child_nodes.compact.each { |c| walk(c) }
        end
      end

      # @param call [PhlexCall]
      # @return [void]
      def process_call(call)
        call.tag? ? check_tag(call) : check_helper(call)
      end

      # @param call [PhlexCall] an HTML tag call
      # @return [void]
      def check_tag(call)
        children = collect_block_children(call.block_node)
        has_text = call.forwarded_block? ||
                   call.arg_has_text? ||
                   call.block_has_text?(children)
        check_node(
          build_tag_node(call, children: children, text_content: has_text)
        )
      end

      # @param call [PhlexCall] a non-tag method call
      # @return [void]
      def check_helper(call)
        codes, has_text = analyze_helper_block(call)
        helper = PhlexNode.build_helper(
          call.call_node,
          block_body_codes: codes,
          block_has_text_children: has_text,
          configuration: configuration
        )
        check_node(helper)
        walk_block(call.block_node)
      end

      # @param block_node [Prism::BlockNode, nil]
      # @return [Array<PhlexNode>] the tags nested in the block, minus
      #   any with a configured inaccessible-wrapper class
      def collect_block_children(block_node)
        return [] unless block_node

        [].tap { |c| gather_children(block_node, c) }
      end

      # Checks every call under `parent`, appending the tags it finds
      # to `result`.
      #
      # @param parent [Prism::Node]
      # @param result [Array<PhlexNode>] mutated in place
      # @return [void]
      def gather_children(parent, result)
        parent.child_nodes.compact.each do |child|
          child_call = PhlexCall.wrap(child)
          if child_call&.tag?
            gather_tag_child(child_call, result)
          elsif child_call
            check_helper(child_call)
          else
            gather_children(child, result)
          end
        end
      end

      def gather_tag_child(call, result)
        kids = collect_block_children(call.block_node)
        has_text = call.arg_has_text? ||
                   call.block_has_text?(
                     kids,
                     accessible_wrapper: accessible_wrapper_tag?(call)
                   )
        tag = build_tag_node(call, children: kids, text_content: has_text)
        check_node(tag)
        result << tag unless inaccessible_wrapper_tag?(call)
      end

      def inaccessible_wrapper_tag?(call)
        wrapper_class_match?(call, configuration.inaccessible_wrapper_classes)
      end

      def accessible_wrapper_tag?(call)
        wrapper_class_match?(
          call, configuration.accessible_wrapper_classes
        )
      end

      def wrapper_class_match?(call, classes)
        return false if classes.empty?

        call.class_values.any? { |klass| classes.include?(klass) }
      end

      # @param call [PhlexCall] a non-tag method call
      # @return [Array((Array<String>, nil), Boolean)] the Ruby source
      #   of each helper call in the call's block (nil if there are
      #   none), and whether the block emits text
      def analyze_helper_block(call)
        block = call.block_node
        return [nil, false] unless block

        codes = []
        has_text = scan_block_content(block, codes)
        [codes.empty? ? nil : codes, has_text]
      end

      def scan_block_content(node, codes)
        node.child_nodes.compact.each do |child|
          return true if visit_helper_block_child(child, codes)
        end
        false
      end

      def visit_helper_block_child(child, codes)
        child_call = PhlexCall.wrap(child)
        return handle_call_block_child(child_call, codes) if child_call

        block_child_text?(child) || scan_block_content(child, codes)
      end

      def handle_call_block_child(child_call, codes)
        return false if child_call.tag? && inaccessible_wrapper_tag?(child_call)
        return true if tag_call_has_text_block?(child_call)
        return false if child_call.tag?

        codes << child_call.call_node.slice
        false
      end

      def block_child_text?(child)
        child.is_a?(Prism::YieldNode) ||
          BlockTextScanner.non_blank_string_literal?(child)
      end

      def tag_call_has_text_block?(child_call)
        child_call.tag? && !child_call.block.nil?
      end

      def walk_block(block_node)
        return unless block_node

        block_node.child_nodes.compact.each { |c| walk(c) }
      end

      def check_node(node)
        rules.each do |rule_class|
          message = rule_class.check(node)
          next unless message

          @offenses << Offense.new(
            rule: rule_class.rule_name, filename: @filename,
            line: node.line, message: message
          )
        end
      end
    end
  end
end
