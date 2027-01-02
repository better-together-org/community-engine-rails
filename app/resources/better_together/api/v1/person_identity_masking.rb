# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # A person reached through a relationship is named by the same rule as on the web.
      module PersonIdentityMasking
        extend ActiveSupport::Concern

        class_methods do
          # Whether this reader may be shown pseudonyms, and so must not filter or sort by what they hide.
          def hidden_names_possible?(context)
            ::BetterTogether::PersonIdentity.protection_on? &&
              !::BetterTogether::PersonIdentity.member?(context&.dig(:current_user)&.person)
          end

          def probe_safe(records, context)
            return records unless hidden_names_possible?(context)

            open = ::BetterTogether::PersonPolicy::Scope.new(context&.dig(:current_user), ::BetterTogether::Person)
            records.where(id: open.resolve.reorder(nil).select(:id))
          end
        end

        def name
          name_hidden? ? shown_identity.pseudonym : @model.name
        end

        def slug
          @model.slug unless name_hidden?
        end

        def identifier
          @model.identifier unless name_hidden?
        end

        def handle
          identifier
        end

        def profile_image_url
          attachment_url(:profile_image) unless photo_hidden?
        end

        def cover_image_url
          attachment_url(:cover_image) unless photo_hidden?
        end

        private

        def name_hidden?
          !shown_identity.name_visible? && !profile_open?
        end

        def photo_hidden?
          !shown_identity.photo_visible? && !profile_open?
        end

        def profile_open?
          return @profile_open if defined?(@profile_open)

          @profile_open = ::BetterTogether::PersonPolicy.new(context[:current_user], @model).show?
        end

        # Not `identity`: JSONAPI::Resource has a public method of that name.
        def shown_identity
          @shown_identity ||= ::BetterTogether::PersonIdentity.new(
            @model, viewer: context[:current_user]&.person, member: viewer_member?,
                    context: context[:conversation_identity] ? :conversation : :content
          )
        end

        # Asked once per request, not once per person listed.
        def viewer_member?
          return context[:identity_member] if context.key?(:identity_member)

          context[:identity_member] = ::BetterTogether::PersonIdentity.member?(context[:current_user]&.person)
        end
      end
    end
  end
end
