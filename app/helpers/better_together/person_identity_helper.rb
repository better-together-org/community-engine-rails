# frozen_string_literal: true

module BetterTogether
  # Views name people through here, so the viewer is always taken into account (see PersonIdentity).
  module PersonIdentityHelper
    def person_identity(person, context: :content)
      BetterTogether::PersonIdentity.new(person, viewer: identity_viewer, member: identity_member?, context:)
    end

    # For an actor that may be a person or something else, such as a community or robot.
    def identity_name(actor, context: :content)
      return actor&.name unless actor.is_a?(BetterTogether::Person)

      person_identity(actor, context:).name
    end

    # Filter choices. Someone whose name is hidden is left out, and non-members are not given handles.
    def author_filter_options(authors)
      shown = authors.select { |author| person_identity(author, context: :credit).name_visible? }

      shown.map { |author| [identity_member? ? author.select_option_title : author.name, author.id] }
    end

    # Live comments go to members on their own stream, rendered as members see them.
    def comment_streamables(commentable)
      BetterTogether::PersonIdentity.protection_on? && identity_member? ? [commentable, :members] : [commentable]
    end

    def assume_member_viewer
      @identity_member = true
    end

    # Which answer cached fragments hold. Anyone who sees themselves differently from others gets their own copy.
    def identity_audience
      return identity_viewer ? "outsider:#{identity_viewer.id}" : 'outsiders' unless identity_member?
      return 'members' unless identity_viewer&.privacy_private?

      "member:#{identity_viewer.id}"
    end

    private

    def identity_viewer
      return @identity_viewer if defined?(@identity_viewer)

      @identity_viewer = respond_to?(:safe_current_person) ? safe_current_person : nil
    end

    # Mail goes to account holders about their own activity, so it names people as members see them.
    # A broadcast renderer has no viewer, so it gets the signed-out answer.
    def identity_member?
      return @identity_member if defined?(@identity_member)

      @identity_member = identity_mail? || platform_member_viewer?
    end

    def identity_mail?
      respond_to?(:mailer_view?, true) && mailer_view?
    end

    def platform_member_viewer?
      return false unless identity_viewer && ::Current.platform

      BetterTogether::PlatformMembers.new(::Current.platform).include?(identity_viewer)
    end
  end
end
