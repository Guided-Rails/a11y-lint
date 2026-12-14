# frozen_string_literal: true

require "test_helper"

module A11y
  module Lint
    module Rules
      class TestHeadingLevelSkippedErb < Minitest::Test
        def test_h2_followed_by_h4_reports_offense
          source = <<~ERB
            <h2>Billing</h2>
            <h4>Invoices</h4>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal("HeadingLevelSkipped", offenses[0].rule)
          assert_equal(2, offenses[0].line)
          assert_equal(skip_message(4, after: 2), offenses[0].message)
        end

        def test_levels_in_order_pass
          source = <<~ERB
            <h1>Account</h1>
            <h2>Billing</h2>
            <h3>Invoices</h3>
            <h4>March</h4>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_first_heading_is_ignored
          source = <<~ERB
            <h3>Invoices</h3>
            <h4>March</h4>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_moving_back_up_several_levels_passes
          source = <<~ERB
            <h2>Billing</h2>
            <h3>Invoices</h3>
            <h4>March</h4>
            <h2>Team</h2>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_repeating_a_level_passes
          source = <<~ERB
            <h2>Billing</h2>
            <h2>Team</h2>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_every_skip_is_reported
          source = <<~ERB
            <h1>Account</h1>
            <h3>Invoices</h3>
            <h2>Team</h2>
            <h5>Members</h5>
          ERB

          offenses = run_linter(source)

          assert_equal([2, 4], offenses.map(&:line))
          assert_equal(skip_message(3, after: 1), offenses[0].message)
          assert_equal(skip_message(5, after: 2), offenses[1].message)
        end

        def test_headings_nested_in_other_elements_are_compared
          source = <<~ERB
            <header>
              <h2>Billing</h2>
            </header>
            <section>
              <div>
                <h4>Invoices</h4>
              </div>
            </section>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(6, offenses[0].line)
        end

        def test_file_without_headings_passes
          source = <<~ERB
            <p>No headings here</p>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_headings_mentioned_in_text_are_ignored
          source = <<~ERB
            <p>Use <h2> for sections, never jump to <h4>.</p>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_heading_after_a_render_is_still_compared
          source = <<~ERB
            <h2>Billing</h2>
            <%= render "invoices" %>
            <h4>March</h4>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(3, offenses[0].line)
        end

        def test_layout_with_yield_is_still_checked
          source = <<~ERB
            <h1>Account</h1>
            <%= yield %>
            <h3>Footer links</h3>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(3, offenses[0].line)
        end

        def test_heading_inside_a_loop_is_compared
          source = <<~ERB
            <h2>Invoices</h2>
            <% invoices.each do |invoice| %>
              <h4><%= invoice.number %></h4>
            <% end %>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(3, offenses[0].line)
        end

        def test_heading_inside_an_output_block_is_compared
          source = <<~ERB
            <h2>Billing</h2>
            <%= form_with(model: invoice) do |form| %>
              <h3>Details</h3>
              <h5>Notes</h5>
            <% end %>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(4, offenses[0].line)
        end

        def test_branches_are_not_read_one_after_another
          source = <<~ERB
            <h3>Invoices</h3>
            <% if invoices.empty? %>
              <h2>Nothing to pay</h2>
            <% else %>
              <h4>March</h4>
            <% end %>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_skip_inside_a_branch_reports_offense
          source = <<~ERB
            <h2>Billing</h2>
            <% if invoices.any? %>
              <h3>Invoices</h3>
            <% else %>
              <h4>Nothing to pay</h4>
            <% end %>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(5, offenses[0].line)
          assert_equal(skip_message(4, after: 2), offenses[0].message)
        end

        def test_heading_after_branches_passes_if_any_branch_allows_it
          source = <<~ERB
            <h1>Account</h1>
            <% if admin? %>
              <h2>Billing</h2>
            <% else %>
              <h2>Plan</h2>
              <h3>Usage</h3>
            <% end %>
            <h4>This month</h4>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_heading_after_branches_reports_if_every_branch_skips
          source = <<~ERB
            <h1>Account</h1>
            <% if admin? %>
              <h2>Billing</h2>
            <% else %>
              <h3>Plan</h3>
            <% end %>
            <h5>This month</h5>
          ERB

          offenses = run_linter(source)

          assert_equal([5, 7], offenses.map(&:line))
          assert_equal(skip_message(3, after: 1), offenses[0].message)
          assert_equal(skip_message(5, after: 3), offenses[1].message)
        end

        def test_if_without_else_gives_the_benefit_of_the_doubt
          source = <<~ERB
            <h2>Billing</h2>
            <% if invoices.any? %>
              <h3>Invoices</h3>
            <% end %>
            <h4>March</h4>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_if_without_else_reports_when_both_paths_skip
          source = <<~ERB
            <h1>Account</h1>
            <% if invoices.any? %>
              <h2>Invoices</h2>
            <% end %>
            <h4>March</h4>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(5, offenses[0].line)
          assert_equal(skip_message(4, after: 2), offenses[0].message)
        end

        def test_first_heading_on_one_path_is_ignored
          source = <<~ERB
            <% if show_title? %>
              <h1>Account</h1>
            <% end %>
            <h3>Invoices</h3>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_elsif_branches_are_separate
          source = <<~ERB
            <h3>Invoices</h3>
            <% if paid? %>
              <h2>Paid</h2>
            <% elsif overdue? %>
              <h4>Overdue</h4>
            <% else %>
              <h4>Due</h4>
            <% end %>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_unless_branches_are_separate
          source = <<~ERB
            <h3>Invoices</h3>
            <% unless invoices.empty? %>
              <h2>Summary</h2>
            <% else %>
              <h4>Nothing to pay</h4>
            <% end %>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_case_branches_are_separate
          source = <<~ERB
            <h3>Invoices</h3>
            <% case status %>
            <% when :paid %>
              <h2>Paid</h2>
            <% when :overdue %>
              <h4>Overdue</h4>
            <% end %>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_branches_on_one_line_are_separate
          source = <<~ERB
            <h3>Invoices</h3>
            <% if paid? %><h2>Paid</h2><% else %><h4>Due</h4><% end %>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_erb_inside_html_tags_does_not_hide_branches
          source = <<~ERB
            <h3 class="<%= title_class %>">Invoices</h3>
            <div <% if compact? %>class="compact"<% end %>>
              <% if paid? %>
                <h2>Paid</h2>
              <% else %>
                <h4 id="<%= dom_id(invoice) %>">Due</h4>
              <% end %>
            </div>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_trim_mode_tags_are_understood
          source = <<~ERB
            <h3>Invoices</h3>
            <%- if paid? -%>
              <h2>Paid</h2>
            <%- else -%>
              <h4>Due</h4>
            <%- end -%>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_erb_comments_are_not_read_as_code
          source = <<~ERB
            <h3>Invoices</h3>
            <%# if this were code, the template would not parse %>
            <% if paid? %>
              <h2>Paid</h2>
            <% else %>
              <h4>Due</h4>
            <% end %>
          ERB

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_unparseable_ruby_falls_back_to_reading_in_order
          source = <<~ERB
            <h3>Invoices</h3>
            <% if paid? %>
              <h2>Paid</h2>
            <% else %>
              <h4>Due</h4>
          ERB

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(5, offenses[0].line)
        end

        def test_sets_filename_on_offense
          source = <<~ERB
            <h2>Billing</h2>
            <h4>Invoices</h4>
          ERB

          offenses = run_linter(source, filename: "app/views/show.html.erb")

          assert_equal("app/views/show.html.erb", offenses[0].filename)
        end

        private

        def skip_message(level, after:)
          previous = "the previous heading is <h#{after}>"

          "<h#{level}> skips a heading level, #{previous} (WCAG 1.3.1)"
        end

        def run_linter(source, filename: "test.html.erb")
          ErbRunner.new([HeadingLevelSkipped]).run(
            source, filename: filename
          )
        end
      end
    end
  end
end
