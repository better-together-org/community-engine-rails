# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # A person reached through a relationship is named by the same rule as on the web.
      module PersonIdentityMasking
        def name
          name_hidden? ? identity.pseudonym : @model.name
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
          !identity.name_visible? && !profile_open?
        end

        def photo_hidden?
          !identity.photo_visible? && !profile_open?
        end

        def profile_open?
          return @profile_open if defined?(@profile_open)

          @profile_open = ::BetterTogether::PersonPolicy.new(context[:current_user], @model).show?
        end

        def identity
          @identity ||= ::BetterTogether::PersonIdentity.for(
            @model, viewer: context[:current_user]&.person,
                    context: context[:conversation_identity] ? :conversation : :content
          )
        end
      end
    end
  end
end
