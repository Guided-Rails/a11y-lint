# frozen_string_literal: true

require "test_helper"

module A11y
  module Lint
    module Rules
      class TestHeadingLevelSkippedPhlex < Minitest::Test
        def test_h2_followed_by_h4_reports_offense
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                h4 { "Invoices" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal("HeadingLevelSkipped", offenses[0].rule)
          assert_equal(4, offenses[0].line)
          assert_equal(skip_message(4, after: 2), offenses[0].message)
        end

        def test_levels_in_order_pass
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h1 { "Account" }
                h2 { "Billing" }
                h3 { "Invoices" }
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_first_heading_is_ignored
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h3 { "Invoices" }
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_moving_back_up_several_levels_passes
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                h3 { "Invoices" }
                h4 { "March" }
                h2 { "Team" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_repeating_a_level_passes
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                h2 { "Team" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_every_skip_is_reported
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h1 { "Account" }
                h3 { "Invoices" }
                h2 { "Team" }
                h5 { "Members" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal([4, 6], offenses.map(&:line))
          assert_equal(skip_message(3, after: 1), offenses[0].message)
          assert_equal(skip_message(5, after: 2), offenses[1].message)
        end

        def test_headings_nested_in_other_tags_are_compared
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                header do
                  h2 { "Billing" }
                end
                section do
                  div do
                    h4 { "Invoices" }
                  end
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(8, offenses[0].line)
        end

        def test_view_without_headings_passes
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                p { "No headings here" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_heading_after_a_render_is_still_compared
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                render Invoices.new
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(5, offenses[0].line)
        end

        def test_heading_after_a_helper_method_call_is_still_compared
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                invoices_table
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(5, offenses[0].line)
        end

        def test_each_method_is_checked_on_its_own
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h1 { "Account" }
                billing
              end

              def billing
                h3 { "Invoices" }
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_skip_inside_a_helper_method_reports_offense
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h1 { "Account" }
                billing
              end

              def billing
                h2 { "Invoices" }
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(9, offenses[0].line)
        end

        def test_heading_inside_a_loop_is_compared
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Invoices" }
                invoices.each do |invoice|
                  h4 { invoice.number }
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(5, offenses[0].line)
        end

        def test_heading_inside_a_helper_block_is_compared
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                form_with(model: invoice) do |form|
                  h3 { "Details" }
                  h5 { "Notes" }
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(6, offenses[0].line)
        end

        def test_branches_are_not_read_one_after_another
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h3 { "Invoices" }
                if invoices.empty?
                  h2 { "Nothing to pay" }
                else
                  h4 { "March" }
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_skip_inside_a_branch_reports_offense
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                if invoices.any?
                  h3 { "Invoices" }
                else
                  h4 { "Nothing to pay" }
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(7, offenses[0].line)
          assert_equal(skip_message(4, after: 2), offenses[0].message)
        end

        def test_heading_after_branches_passes_if_any_branch_allows_it
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h1 { "Account" }
                if admin?
                  h2 { "Billing" }
                else
                  h2 { "Plan" }
                  h3 { "Usage" }
                end
                h4 { "This month" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_heading_after_branches_reports_if_every_branch_skips
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h1 { "Account" }
                if admin?
                  h2 { "Billing" }
                else
                  h3 { "Plan" }
                end
                h5 { "This month" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal([7, 9], offenses.map(&:line))
          assert_equal(skip_message(3, after: 1), offenses[0].message)
          assert_equal(skip_message(5, after: 3), offenses[1].message)
        end

        def test_if_without_else_gives_the_benefit_of_the_doubt
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                if invoices.any?
                  h3 { "Invoices" }
                end
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_if_without_else_reports_when_both_paths_skip
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h1 { "Account" }
                if invoices.any?
                  h2 { "Invoices" }
                end
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_equal(1, offenses.length)
          assert_equal(7, offenses[0].line)
          assert_equal(skip_message(4, after: 2), offenses[0].message)
        end

        def test_modifier_if_gives_the_benefit_of_the_doubt
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                h3 { "Invoices" } if invoices.any?
                h4 { "March" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_first_heading_on_one_path_is_ignored
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h1 { "Account" } if show_title?
                h3 { "Invoices" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_elsif_branches_are_separate
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h3 { "Invoices" }
                if paid?
                  h2 { "Paid" }
                elsif overdue?
                  h4 { "Overdue" }
                else
                  h4 { "Due" }
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_unless_branches_are_separate
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h3 { "Invoices" }
                unless invoices.empty?
                  h2 { "Summary" }
                else
                  h4 { "Nothing to pay" }
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_case_branches_are_separate
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h3 { "Invoices" }
                case status
                when :paid
                  h2 { "Paid" }
                when :overdue
                  h4 { "Overdue" }
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_pattern_matching_branches_are_separate
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h3 { "Invoices" }
                case invoice
                in { paid: true }
                  h2 { "Paid" }
                in { overdue: true }
                  h4 { "Overdue" }
                else
                  h4 { "Due" }
                end
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_ternary_branches_are_separate
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h3 { "Invoices" }
                paid? ? h2 { "Paid" } : h4 { "Due" }
              end
            end
          RUBY

          offenses = run_linter(source)

          assert_empty(offenses)
        end

        def test_sets_filename_on_offense
          source = <<~RUBY
            class TestView < Phlex::HTML
              def view_template
                h2 { "Billing" }
                h4 { "Invoices" }
              end
            end
          RUBY

          offenses = run_linter(source, filename: "app/views/show_view.rb")

          assert_equal("app/views/show_view.rb", offenses[0].filename)
        end

        private

        def skip_message(level, after:)
          previous = "the previous heading is <h#{after}>"

          "<h#{level}> skips a heading level, #{previous} (WCAG 1.3.1)"
        end

        def run_linter(source, filename: "test_view.rb")
          PhlexRunner.new([HeadingLevelSkipped]).run(
            source, filename: filename
          )
        end
      end
    end
  end
end
