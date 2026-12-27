# frozen_string_literal: true

module BetterTogether
  module Joatu
    # Base controller for Joatu resources, adds notification mark-as-read helpers
    class JoatuController < BetterTogether::FriendlyResourceController
      include BetterTogether::NotificationReadable

      # Normalize translated params so base keys are populated for current locale.
      # This helps presence validations (esp. for ActionText) during create/update
      # when forms submit locale-suffixed fields like `description_en`.
      def resource_params # rubocop:todo Metrics/CyclomaticComplexity, Metrics/MethodLength
        rp = super
        return rp unless rp.is_a?(ActionController::Parameters) || rp.is_a?(Hash)

        locale = I18n.locale.to_s
        %w[name description].each do |attr|
          localized_key_sym = :"#{attr}_#{locale}"
          localized_key_str = "#{attr}_#{locale}"
          next if rp.key?(attr) && rp[attr].present?

          val = rp[localized_key_sym] || rp[localized_key_str]
          rp[attr] = val if val.present?
        end

        rp
      end

      private

      # Safely resolve a source_type parameter to a valid Joatu model class
      # Allow-list only classes that include the Exchange concern to prevent security issues
      def joatu_source_class(source_type_param)
        param_type = source_type_param.to_s

        # Dynamically build allow-list from models that include the Exchange concern
        valid_source_types = BetterTogether::Joatu::Exchange.included_in_models

        valid_source_types.find { |klass| klass.to_s == param_type }
      end

      # The offer or request named by type and id, only when this person may see it. Copying from or
      # linking to a record discloses it, so being allowed to create is not enough.
      def visible_exchange(type, id)
        record = joatu_source_class(type)&.find_by(id:)
        record if record && policy(record).show?
      end

      # For create and update: refuses a request that names a record to link which this person cannot see.
      def require_visible_link_targets
        return if named_link_targets.all? { |type, id| visible_exchange(type, id) }

        render_not_found
      end

      def named_link_targets
        form = params[resource_name]
        form = {} unless form.respond_to?(:dig)
        top = [params[:source_type] || form[:source_type], params[:source_id] || form[:source_id]]

        [top, *nested_link_targets(form)].reject { |_type, id| id.blank? }
      end

      def nested_link_targets(form)
        %i[response_links_as_response_attributes response_links_as_source_attributes].flat_map do |key|
          rows = form[key]
          rows = rows.values if rows.respond_to?(:values) && !rows.key?(:source_id) && !rows.key?(:response_id)
          Array.wrap(rows).flat_map do |row|
            [[row[:source_type], row[:source_id]], [row[:response_type], row[:response_id]]]
          end
        end
      end
    end
  end
end
