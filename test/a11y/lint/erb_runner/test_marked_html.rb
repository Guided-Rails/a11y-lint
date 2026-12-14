# frozen_string_literal: true

require "test_helper"

module A11y
  module Lint
    class ErbRunner
      class TestMarkedHtml < Minitest::Test
        def test_template_without_erb_is_unchanged
          marked = MarkedHtml.new("<h1>Welcome</h1>")

          assert_equal("<h1>Welcome</h1>", marked.html)
          assert_empty(marked.codes)
        end

        def test_statement_tag_leaves_a_numbered_comment
          marked = MarkedHtml.new("<% if admin? %><h2>Admin</h2><% end %>")

          if_marker = "<!--A11Y_LINT_ERB_CODE_0-->"
          end_marker = "<!--A11Y_LINT_ERB_CODE_1-->"
          assert_equal(
            "#{if_marker}<h2>Admin</h2>#{end_marker}", marked.html
          )
          assert_equal([" if admin? ", " end "], marked.codes)
        end

        def test_output_tag_leaves_the_output_marker_and_a_comment
          marked = MarkedHtml.new("<p><%= name %></p>")

          assert_equal(
            "<p>A11Y_LINT_ERB_OUTPUT<!--A11Y_LINT_ERB_CODE_0--></p>",
            marked.html
          )
          assert_equal([" name "], marked.codes)
        end

        def test_raw_output_tag_code_excludes_the_second_equals_sign
          marked = MarkedHtml.new("<p><%== name %></p>")

          assert_equal([" name "], marked.codes)
        end

        def test_trim_markers_are_not_part_of_the_code
          marked = MarkedHtml.new("<%- if admin? -%>")

          assert_equal([" if admin? "], marked.codes)
        end

        def test_erb_comment_is_removed
          marked = MarkedHtml.new("<p><%# a note %></p>")

          assert_equal("<p></p>", marked.html)
          assert_empty(marked.codes)
        end

        def test_literal_erb_tag_is_removed
          marked = MarkedHtml.new("<p><%% if admin? %></p>")

          assert_equal("<p></p>", marked.html)
          assert_empty(marked.codes)
        end

        def test_output_tag_in_an_attribute_value_gets_no_comment
          marked = MarkedHtml.new('<img src="<%= url %>" alt="Logo">')

          assert_equal(
            '<img src="A11Y_LINT_ERB_OUTPUT" alt="Logo">', marked.html
          )
          assert_empty(marked.codes)
        end

        def test_statement_tags_inside_an_html_tag_get_no_comment
          source = '<div <% if compact? %>class="compact"<% end %>>Hi</div>'

          marked = MarkedHtml.new(source)

          assert_equal('<div class="compact">Hi</div>', marked.html)
          assert_empty(marked.codes)
        end

        def test_tag_after_an_html_tag_closes_gets_a_comment_again
          marked = MarkedHtml.new('<a href="<%= url %>"><%= name %></a>')

          assert_equal([" name "], marked.codes)
        end

        def test_code_index_reads_a_marker_comment
          assert_equal(12, MarkedHtml.code_index("A11Y_LINT_ERB_CODE_12"))
        end

        def test_code_index_is_nil_for_any_other_comment
          assert_nil(MarkedHtml.code_index(" Good: img with alt "))
        end
      end
    end
  end
end
