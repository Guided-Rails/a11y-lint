# frozen_string_literal: true

require "nokogiri"
require_relative "erb_runner/marked_html"
require_relative "erb_runner/scope_builder"

module A11y
  module Lint
    # Parses ERB templates and checks them against accessibility rules.
    class ErbRunner
      ERB_TAG = /<%.*?%>/m
      ERB_OUTPUT_TAG = /<%=\s*(.*?)\s*-?%>/m
      ERB_OUTPUT_MARKER = "A11Y_LINT_ERB_OUTPUT"
      VOID_ELEMENTS = %w[
        area base br col embed hr img input
        link meta param source track wbr
      ].freeze

      # @param rules [Array<Class<NodeRule>, Class<FileRule>>, nil] the
      #   rule classes to check; defaults to the configuration's enabled
      #   rules
      # @param configuration [Configuration]
      def initialize(rules = nil, configuration: Configuration.new)
        rules ||= configuration.enabled_rules
        @file_rules, @rules = rules.partition { |rule| rule < FileRule }
        @configuration = configuration
      end

      # @param source [String] the ERB template's source
      # @param filename [String] the name to report offenses under
      # @return [Array<Offense>]
      def run(source, filename:)
        @filename = filename
        @offenses = []

        check_html_nodes(source)
        check_erb_output_tags(source)

        @offenses
      end

      private

      # `rules` holds the per-node rules.
      attr_reader :rules, :file_rules, :configuration

      def check_html_nodes(source)
        marked_html = MarkedHtml.new(source)
        html = marked_html.html
        doc = Nokogiri::HTML4::DocumentFragment.parse(html)

        doc.traverse do |nokogiri_node|
          next unless nokogiri_node.element?
          next unless source_confirmed_element?(html, nokogiri_node.name)

          node = build_erb_element_node(nokogiri_node)
          check_node(node)
        end

        check_file_rules(doc, marked_html)
      end

      # An ERB template is a single scope: see {FileRule}.
      #
      # @param doc [Nokogiri::HTML4::DocumentFragment]
      # @param marked_html [MarkedHtml] the HTML `doc` was parsed from
      # @return [void]
      def check_file_rules(doc, marked_html)
        return if file_rules.empty?

        scope = build_scope(doc, marked_html)
        file_rules.each do |rule_class|
          @offenses.concat(rule_class.check([scope], filename: @filename))
        end
      end

      # @param doc [Nokogiri::HTML4::DocumentFragment]
      # @param marked_html [MarkedHtml] the HTML `doc` was parsed from
      # @return [Array<ErbElementNode, Branches>]
      def build_scope(doc, marked_html)
        builder = ScopeBuilder.new(marked_html) do |nokogiri_node|
          name = nokogiri_node.name
          next unless source_confirmed_element?(marked_html.html, name)

          build_erb_element_node(nokogiri_node)
        end
        builder.build(doc)
      end

      def build_erb_element_node(nokogiri_node)
        ErbElementNode.new(
          nokogiri_node: nokogiri_node,
          line: nokogiri_node.line,
          configuration: configuration
        )
      end

      def source_confirmed_element?(html, tag_name)
        VOID_ELEMENTS.include?(tag_name) || html.include?("</#{tag_name}>")
      end

      def check_erb_output_tags(source)
        source.scan(ERB_OUTPUT_TAG) do
          match = Regexp.last_match
          code = match[1]
          line = source[0...match.begin(0)].count("\n") + 1
          check_node(
            build_erb_output_node(source, code, line, match.end(0))
          )
        end
      end

      def build_erb_output_node(source, code, line, match_end)
        block_body_codes, block_has_text =
          extract_block_info(source, code, match_end)

        ErbOutputNode.new(
          ruby_code: code, line: line,
          block_body_codes: block_body_codes,
          block_has_text_children: block_has_text
        )
      end

      # @param source [String] the whole template
      # @param code [String] the Ruby code of one output tag
      # @param match_end [Integer] the offset in `source` just past
      #   that tag
      # @return [Array((Array<String>, nil), Boolean)] see
      #   {#visible_codes_and_text}; `[nil, false]` if the tag doesn't
      #   open a block or the block is never closed
      def extract_block_info(source, code, match_end)
        return [nil, false] unless code.match?(/\s+do\s*\z/)

        rest = source[match_end..]
        end_match = rest.match(/<%-?\s*end\s*-?%>/m)
        return [nil, false] unless end_match

        block_content = rest[0...end_match.begin(0)]
        visible_codes_and_text(block_content)
      end

      # Splits a block's content into its output tags and whether it has
      # any other text, counting only what is "visible": not inside a
      # hidden-wrapper element (per configuration).
      #
      # @param block_content [String] the template source between a
      #   block's opening tag and its `end`
      # @return [Array(Array<String>, Boolean)] the Ruby code of each
      #   visible output tag, and whether there is visible text besides
      #   the output tags
      def visible_codes_and_text(block_content)
        indexed_codes = []
        html = indexed_marker_html(block_content, indexed_codes)
        fragment = Nokogiri::HTML4::DocumentFragment.parse(html)
        strip_inaccessible_wrappers!(fragment)

        remaining = fragment.to_html
        visible_codes = indexed_codes.each_with_index.filter_map do |code, i|
          code if remaining.include?("#{ERB_OUTPUT_MARKER}#{i}_")
        end
        [visible_codes, non_marker_text?(remaining)]
      end

      def indexed_marker_html(block_content, codes)
        block_content.gsub(ERB_OUTPUT_TAG) do
          codes << Regexp.last_match(1).strip
          "#{ERB_OUTPUT_MARKER}#{codes.length - 1}_"
        end.gsub(ERB_TAG, "")
      end

      def non_marker_text?(html)
        !html.gsub(/#{ERB_OUTPUT_MARKER}\d+_/, "").strip.empty?
      end

      def strip_inaccessible_wrappers!(node)
        return if configuration.inaccessible_wrapper_classes.empty?

        node.element_children.each do |child|
          if inaccessible_wrapper_element?(child)
            child.remove
          else
            strip_inaccessible_wrappers!(child)
          end
        end
      end

      def inaccessible_wrapper_element?(node)
        value = node.attributes["class"]&.value
        return false unless value.is_a?(String)

        classes = configuration.inaccessible_wrapper_classes
        value.split.any? { |klass| classes.include?(klass) }
      end

      def check_node(node)
        rules.each do |rule_class|
          message = rule_class.check(node)
          next unless message

          @offenses << Offense.new(
            rule: rule_class.rule_name,
            filename: @filename,
            line: node.line,
            message: message
          )
        end
      end
    end
  end
end
