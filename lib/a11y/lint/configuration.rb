# frozen_string_literal: true

require "yaml"

module A11y
  module Lint
    # Loads and stores rule configuration from a YAML file.
    class Configuration
      DEFAULT_FILE = ".a11y-lint.yml"

      # @param config_hash [Hash{String => Object}] the parsed contents
      #   of a `.a11y-lint.yml` file
      def initialize(config_hash = {})
        @config = config_hash
      end

      # @param path [String, nil] path to a configuration file. When
      #   nil, the nearest `.a11y-lint.yml` at or above `search_path`
      #   is used.
      # @param search_path [String] file or directory to start the
      #   upward search from
      # @return [Configuration] the default configuration if no file
      #   is found
      def self.load(path = nil, search_path: Dir.pwd)
        path ||= find_config_file(search_path)
        return new unless path && File.exist?(path)

        config_hash = YAML.safe_load_file(path) || {}
        new(config_hash)
      end

      # Searches `start_dir` and then each parent directory for a
      # `.a11y-lint.yml`.
      #
      # @param start_dir [String] a directory, or a file whose directory
      #   is used
      # @return [String, nil] the path of the nearest configuration
      #   file, or nil if there is none
      def self.find_config_file(start_dir)
        dir = File.expand_path(start_dir)
        dir = File.dirname(dir) unless File.directory?(dir)

        loop do
          candidate = File.join(dir, DEFAULT_FILE)
          return candidate if File.exist?(candidate)

          parent = File.dirname(dir)
          return nil if parent == dir

          dir = parent
        end
      end
      private_class_method :find_config_file

      # @param rule_name [String] e.g. `"ImgMissingAlt"`
      # @return [Boolean] false only if the file sets the rule's
      #   `Enabled` key to false
      def enabled?(rule_name)
        return true unless @config.key?(rule_name)

        @config.dig(rule_name, "Enabled") != false
      end

      # @return [Array<String>] class names that wrap content hidden
      #   from assistive technology, which doesn't count toward an
      #   element's accessible name
      def inaccessible_wrapper_classes
        @inaccessible_wrapper_classes ||=
          Array(@config["inaccessible_wrapper_classes"]).map(&:to_s).freeze
      end

      # @return [Array<String>] class names that wrap content visible
      #   only to assistive technology (e.g. `sr-only`), which counts
      #   toward an element's accessible name
      def accessible_wrapper_classes
        @accessible_wrapper_classes ||=
          Array(@config["accessible_wrapper_classes"]).map(&:to_s).freeze
      end

      # @return [Array<Class<NodeRule>, Class<FileRule>>] every rule
      #   class the configuration doesn't disable
      def enabled_rules
        Rules.constants.filter_map do |name|
          klass = Rules.const_get(name)
          next unless rule_class?(klass)

          klass if enabled?(klass.rule_name)
        end
      end

      private

      # @param constant [Object] a constant defined under {Rules}
      # @return [Boolean]
      def rule_class?(constant)
        return false unless constant.is_a?(Class)

        [NodeRule, FileRule].any? { |base| constant < base }
      end
    end
  end
end
