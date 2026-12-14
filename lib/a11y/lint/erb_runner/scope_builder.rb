# frozen_string_literal: true

require "prism"

module A11y
  module Lint
    class ErbRunner
      # Builds the scope a {FileRule} walks for an ERB template: its
      # elements in document order, with a {Branches} wherever the
      # template's Ruby code branches.
      #
      # It works by writing the template out as plain Ruby. Each ERB tag
      # contributes its code, and each element becomes a call that names
      # it by number. So this template
      #
      #   <% if admin? %>
      #     <h2>Admin</h2>
      #   <% else %>
      #     <h3>Account</h3>
      #   <% end %>
      #
      # becomes this Ruby, which Prism can parse and {SequenceBuilder}
      # can turn into a sequence, the same way it does for Phlex:
      #
      #   def a11y_lint_template
      #     if admin?
      #     a11y_lint_element(0)
      #     else
      #     a11y_lint_element(1)
      #     end
      #   end
      #
      # The code is wrapped in a method because `yield`, which layouts
      # use, is a syntax error outside one.
      class ScopeBuilder
        ELEMENT_CALL = :a11y_lint_element

        # @param marked_html [MarkedHtml] the template the fragment was
        #   parsed from
        # @yieldparam nokogiri_node [Nokogiri::XML::Element]
        # @yieldreturn [ErbElementNode, nil] the node rules should see
        #   for the element; nil to leave the element out
        def initialize(marked_html, &element_node_for)
          @codes = marked_html.codes
          @element_node_for = element_node_for
          @elements = []
          @ruby_lines = []
        end

        # @param fragment [Nokogiri::HTML4::DocumentFragment]
        # @return [Array<ErbElementNode, Branches>] if the template's
        #   Ruby code can't be parsed, every element in document order
        #   with no {Branches}
        def build(fragment)
          collect(fragment)
          parsed = Prism.parse(ruby_source)
          return @elements.dup if parsed.failure?

          sequence_builder.build(parsed.value)
        end

        private

        # Visits the HTML in document order, numbering each element and
        # writing a line of Ruby for it and for each ERB code marker.
        #
        # @param parent [Nokogiri::XML::Node]
        # @return [void]
        def collect(parent)
          parent.children.each do |child|
            if child.comment?
              collect_code(child)
            elsif child.element?
              collect_element(child)
              collect(child)
            end
          end
        end

        # @param comment [Nokogiri::XML::Comment]
        # @return [void]
        def collect_code(comment)
          index = MarkedHtml.code_index(comment.content)
          @ruby_lines << @codes[index] if index
        end

        # @param nokogiri_node [Nokogiri::XML::Element]
        # @return [void]
        def collect_element(nokogiri_node)
          element = @element_node_for.call(nokogiri_node)
          return unless element

          @ruby_lines << "#{ELEMENT_CALL}(#{@elements.length})"
          @elements << element
        end

        def ruby_source
          ["def a11y_lint_template", *@ruby_lines, "end"].join("\n")
        end

        def sequence_builder
          SequenceBuilder.new { |prism_node| element_for(prism_node) }
        end

        # @param prism_node [Prism::Node]
        # @return [ErbElementNode, nil] nil unless the node is one of
        #   the numbered element calls
        def element_for(prism_node)
          return unless prism_node.is_a?(Prism::CallNode)
          return unless prism_node.name == ELEMENT_CALL

          @elements[prism_node.arguments.arguments.first.value]
        end
      end
    end
  end
end
