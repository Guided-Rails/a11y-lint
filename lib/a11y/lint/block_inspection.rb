# frozen_string_literal: true

module A11y
  module Lint
    # Shared block-content queries for node types.
    # Depends on the host class implementing
    # #block_has_text_children? and #block_body_codes.
    module BlockInspection
      ICON_HELPERS = %w[inline_svg icon svg_icon].freeze

      # Whether the block renders nothing that could name its parent:
      # no text, and only icon helpers or decorative images (or nothing
      # at all).
      #
      # @return [Boolean]
      def block_has_only_icon_helpers?
        return false if block_has_text_children?

        codes = block_body_codes
        return true unless codes&.any?

        codes.all? do |code|
          icon_helper?(code) || decorative_image_tag?(code)
        end
      end

      private

      # @param code [String] Ruby source of one call in the block body
      # @return [Boolean]
      def icon_helper?(code)
        call = RubyCode.new(code).receiverless_call_node
        call && ICON_HELPERS.include?(call.method_name)
      end

      # image_tag counts as decorative only when it lacks a non-empty
      # alt. A non-empty alt provides the accessible name, matching how
      # <a><img alt="Home"></a> is treated by
      # AnchorMissingAccessibleName#child_image_has_alt?.
      #
      # @param code [String] Ruby source of one call in the block body
      # @return [Boolean]
      def decorative_image_tag?(code)
        call = RubyCode.new(code).receiverless_call_node
        call &&
          call.method_name == "image_tag" &&
          !call.keyword_non_empty?(:alt)
      end
    end
  end
end
