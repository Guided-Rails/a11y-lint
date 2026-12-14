# frozen_string_literal: true

module A11y
  module Lint
    class ErbRunner
      # Turns an ERB template into HTML that Nokogiri can parse, leaving
      # markers behind so the Ruby code isn't lost:
      #
      # - Every output tag (`<%= %>`) becomes the text
      #   {ErbRunner::ERB_OUTPUT_MARKER}, so an element that renders Ruby
      #   output counts as having text.
      # - Every tag that runs Ruby code also leaves an HTML comment,
      #   numbered to match {#codes}. {ScopeBuilder} reads those to work
      #   out where the template branches.
      #
      # A tag inside an HTML tag, such as `<img src="<%= url %>">`, gets
      # no comment, because a comment there would break the HTML.
      class MarkedHtml
        CODE_MARKER = "A11Y_LINT_ERB_CODE_"
        ERB_TAG_OR_TEXT = /(<%.*?%>)/m
        OUTPUT_CODE = /\A<%==?(.*?)-?%>\z/m
        STATEMENT_CODE = /\A<%-?(.*?)-?%>\z/m

        # @return [String] the template with its ERB tags replaced
        attr_reader(:html)

        # @return [Array<String>] the Ruby code of each tag that left a
        #   comment; the comment's number is the code's index
        attr_reader(:codes)

        # @param source [String] the ERB template's source
        def initialize(source)
          @html = +""
          @codes = []
          @inside_html_tag = false

          source.split(ERB_TAG_OR_TEXT).each { |piece| append(piece) }
        end

        # @param comment_text [String] the content of an HTML comment
        # @return [Integer, nil] the index into {#codes}; nil if the
        #   comment isn't one of our markers
        def self.code_index(comment_text)
          comment_text[/\A#{CODE_MARKER}(\d+)\z/o, 1]&.to_i
        end

        private

        # @param piece [String] one ERB tag, or the text between two
        # @return [void]
        def append(piece)
          if !piece.start_with?("<%")
            append_text(piece)
          elsif piece.start_with?("<%=")
            @html << ERB_OUTPUT_MARKER
            append_code_marker(piece[OUTPUT_CODE, 1])
          elsif !comment_or_literal?(piece)
            append_code_marker(piece[STATEMENT_CODE, 1])
          end
        end

        # `<%# %>` is an ERB comment and `<%% %>` prints a literal
        # `<% %>`. Neither runs Ruby code.
        #
        # @param erb_tag [String]
        # @return [Boolean]
        def comment_or_literal?(erb_tag)
          erb_tag.start_with?("<%#", "<%%")
        end

        # @param text [String] template text outside any ERB tag
        # @return [void]
        def append_text(text)
          @html << text

          last_open = text.rindex("<")
          last_close = text.rindex(">")
          return unless last_open || last_close

          @inside_html_tag = (last_open || -1) > (last_close || -1)
        end

        # @param code [String] the Ruby code of one ERB tag
        # @return [void]
        def append_code_marker(code)
          return if @inside_html_tag

          @html << "<!--#{CODE_MARKER}#{@codes.length}-->"
          @codes << code
        end
      end
    end
  end
end
