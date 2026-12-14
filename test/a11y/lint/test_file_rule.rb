# frozen_string_literal: true

require "test_helper"

module A11y
  module Lint
    class TestFileRule < Minitest::Test
      FakeNode = Struct.new(:tag_name, :line)

      def test_rule_name
        assert_equal("FileRule", FileRule.rule_name)
      end

      def test_rule_name_with_subclass
        subclass = Class.new(FileRule)
        stub_const(subclass, "A11y::Lint::Rules::HeadingLevelSkipped")

        assert_equal("HeadingLevelSkipped", subclass.rule_name)
      end

      def test_check_instance_method_raises_when_not_overridden
        assert_raises(NotImplementedError) do
          FileRule.check([], filename: "test.html.erb")
        end
      end

      def test_check_returns_no_offenses_when_none_are_added
        subclass = Class.new(FileRule) do
          def check; end
        end

        offenses = subclass.check([[]], filename: "test.html.erb")

        assert_empty(offenses)
      end

      def test_check_returns_the_offenses_the_rule_adds
        subclass = reporting_rule
        stub_const(subclass, "A11y::Lint::Rules::ReportEverything")
        scopes = [[FakeNode.new("h1", 3)], [FakeNode.new("h2", 9)]]

        offenses = subclass.check(scopes, filename: "app/views/show.html.erb")

        assert_equal(2, offenses.length)
        assert_equal("ReportEverything", offenses[0].rule)
        assert_equal("app/views/show.html.erb", offenses[0].filename)
        assert_equal(3, offenses[0].line)
        assert_equal("saw h1", offenses[0].message)
        assert_equal(9, offenses[1].line)
      end

      private

      def reporting_rule
        Class.new(FileRule) do
          def check
            scopes.flatten.each do |node|
              add_offense(node, "saw #{node.tag_name}")
            end
          end
        end
      end

      def stub_const(klass, name)
        klass.define_singleton_method(:name) { name }
      end
    end
  end
end
