# frozen_string_literal: true

# app/builders/better_together/agreement_builder.rb

module BetterTogether
  # Builder to seed initial agreements
  class AgreementBuilder < Builder # rubocop:disable Metrics/ClassLength
    class << self
      def seed_data
        build_privacy_policy
        build_terms_of_service
        build_code_of_conduct
        build_content_publishing_agreement
        build_community_creation_agreement
        build_profile_publishing_agreement
      end

      def clear_existing
        BetterTogether::AgreementParticipant.delete_all
        BetterTogether::AgreementTerm.delete_all
        BetterTogether::Agreement.delete_all
      end

      # rubocop:todo-next Metrics/AbcSize
      def build_privacy_policy # rubocop:todo Metrics/MethodLength, Metrics/AbcSize
        agreement = BetterTogether::Agreement.find_or_create_by!(identifier: 'privacy_policy') do |a|
          a.protected = true
          a.title = 'Privacy Policy'
          a.description = 'Summary of how we handle your data.'
          a.privacy = 'public'
          a.agreement_kind = 'policy_consent'
          a.required_for = 'registration'
          a.active_for_consent = true
        end

        # Must run before the plain-fields update! below: Postgres validates the row's
        # FK constraints on every UPDATE, not just columns that actually changed, so a
        # dangling page_id (e.g. left over after a prior :js/:feature spec's cleanup
        # deleted the linked page — see spec/rails_helper.rb) would otherwise fail the
        # unrelated field update before ever reaching the code that heals it.
        ensure_agreement_page_link!(
          agreement:,
          page_identifier: 'privacy_policy',
          page_title: 'Privacy Policy',
          page_slug: 'privacy-policy',
          template_path: 'better_together/static_pages/privacy'
        )

        agreement.update!(
          protected: true,
          title: 'Privacy Policy',
          description: 'Summary of how we handle your data.',
          privacy: 'public',
          agreement_kind: 'policy_consent',
          required_for: 'registration',
          active_for_consent: true
        )

        agreement.agreement_terms.find_or_create_by!(identifier: 'privacy_policy_summary') do |term|
          term.protected = true
          term.position = 1
          term.content = 'We respect your privacy and protect your personal information.'
        end
      end

      # rubocop:todo-next Metrics/AbcSize
      def build_terms_of_service # rubocop:todo Metrics/MethodLength, Metrics/AbcSize
        agreement = BetterTogether::Agreement.find_or_create_by!(identifier: 'terms_of_service') do |a|
          a.protected = true
          a.title = 'Terms of Service'
          a.description = 'Rules you agree to when using the platform.'
          a.privacy = 'public'
          a.agreement_kind = 'policy_consent'
          a.required_for = 'registration'
          a.active_for_consent = true
        end

        # See build_privacy_policy for why this must run before the plain-fields update!.
        ensure_agreement_page_link!(
          agreement:,
          page_identifier: 'terms_of_service',
          page_title: 'Terms of Service',
          page_slug: 'terms-of-service',
          template_path: 'better_together/static_pages/terms_of_service'
        )

        agreement.update!(
          protected: true,
          title: 'Terms of Service',
          description: 'Rules you agree to when using the platform.',
          privacy: 'public',
          agreement_kind: 'policy_consent',
          required_for: 'registration',
          active_for_consent: true
        )

        agreement.agreement_terms.find_or_create_by!(identifier: 'terms_of_service_summary') do |term|
          term.protected = true
          term.position = 1
          term.content = 'Use the platform responsibly and respectfully.'
        end
      end

      # rubocop:todo-next Metrics/MethodLength
      def build_code_of_conduct # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
        agreement = BetterTogether::Agreement.find_or_create_by!(identifier: 'code_of_conduct') do |a|
          a.protected = true
          a.title = 'Code of Conduct'
          a.description = 'Community code of conduct and expectations.'
          a.privacy = 'public'
          a.agreement_kind = 'policy_consent'
          a.required_for = 'registration'
          a.active_for_consent = true
        end

        # See build_privacy_policy for why this must run before the plain-fields update!.
        ensure_agreement_page_link!(
          agreement:,
          page_identifier: 'code_of_conduct',
          page_title: 'Code of Conduct',
          page_slug: 'code-of-conduct',
          template_path: 'better_together/static_pages/code_of_conduct'
        )

        agreement.update!(
          protected: true,
          title: 'Code of Conduct',
          description: 'Community code of conduct and expectations.',
          privacy: 'public',
          agreement_kind: 'policy_consent',
          required_for: 'registration',
          active_for_consent: true
        )

        agreement.agreement_terms.find_or_create_by!(identifier: 'code_of_conduct_summary') do |term|
          term.protected = true
          term.position = 1
          term.content = 'Be respectful, inclusive, and considerate to other community members.'
        end
      end

      def build_content_publishing_agreement # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
        agreement = BetterTogether::Agreement.find_or_create_by!(identifier: 'content_publishing_agreement') do |a|
          a.protected = true
          a.title = 'Content Publishing Agreement'
          a.description = 'Consent requirement for making content or identity information publicly visible.'
          a.privacy = 'public'
          a.agreement_kind = 'publishing_consent'
          a.required_for = 'first_publish'
          a.active_for_consent = true
        end

        # See build_privacy_policy for why this must run before the plain-fields update!.
        ensure_agreement_page_link!(
          agreement:,
          page_identifier: 'content_contributor_agreement',
          page_title: 'Content Contributor Agreement',
          page_slug: 'content-contributor-agreement',
          template_path: 'better_together/static_pages/content_contributor_agreement'
        )

        agreement.update!(
          protected: true,
          title: 'Content Publishing Agreement',
          description: 'Consent requirement for making content or identity information publicly visible.',
          privacy: 'public',
          agreement_kind: 'publishing_consent',
          required_for: 'first_publish',
          active_for_consent: true
        )

        agreement.agreement_terms.find_or_create_by!(identifier: 'content_publishing_agreement_summary') do |term|
          term.protected = true
          term.position = 1
          term.content = <<~CONTENT
            Public publishing can expose content and identity information to the wider community and public internet.
            Publishing agents must respect consent, privacy, attribution, safety, and truthful representation,
            and must not expose other people or communities without authorization.
          CONTENT
        end
      end

      def build_profile_publishing_agreement
        agreement = BetterTogether::Agreement.find_or_create_by!(identifier: 'profile_publishing_agreement') do |a|
          a.assign_attributes(profile_publishing_attributes)
        end

        agreement.agreement_terms.find_or_create_by!(identifier: 'profile_publishing_agreement_summary') do |term|
          term.assign_attributes(protected: true, position: 1, content: profile_publishing_summary)
        end

        agreement
      end

      def profile_publishing_attributes
        { protected: true, title: 'Profile Publishing Agreement',
          description: 'Consent requirement for opening your profile to other people.',
          privacy: 'public', agreement_kind: 'policy_consent', required_for: 'none', active_for_consent: true }
      end

      def profile_publishing_summary
        <<~CONTENT
          Opening your profile shows your name, picture, description and the activity listed on your profile
          to the audience you choose. You can return to private at any time. Copies others have already saved
          or shared cannot be recalled. Contact details you have marked public are shown to the same audience.
        CONTENT
      end

      def build_community_creation_agreement # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
        agreement = BetterTogether::Agreement.find_or_create_by!(identifier: 'community_creation_agreement') do |a|
          a.protected = true
          a.title = 'Community Creation Agreement'
          a.description = 'Responsibilities for creating and managing communities on this platform.'
          a.privacy = 'public'
          a.agreement_kind = 'policy_consent'
          a.required_for = 'none'
          a.active_for_consent = true
        end

        agreement.update!(
          protected: true,
          title: 'Community Creation Agreement',
          description: 'Responsibilities for creating and managing communities on this platform.',
          privacy: 'public',
          agreement_kind: 'policy_consent',
          required_for: 'none',
          active_for_consent: true
        )

        agreement.agreement_terms.find_or_create_by!(identifier: 'community_creation_agreement_summary') do |term|
          term.protected = true
          term.position = 1
          term.content = <<~CONTENT
            By creating a community on this platform, you accept the following responsibilities:

            Community Management: You accept responsibility for managing your community in accordance with the
            platform's values and community guidelines. You agree to maintain an active presence and ensure
            the community remains a safe, inclusive space for all members.

            Membership and Invitations: You agree to invite and welcome members in good faith. You will not
            add members without their knowledge or consent, and will manage membership in accordance with
            privacy expectations and the platform's values.

            Content Standards: All content shared within your community must comply with the platform's
            content guidelines. You agree to moderate your community and address violations promptly.
            Community-visible and public content requires all authors to have accepted the content
            publishing agreement.

            Community Visibility: Private communities are visible only to their members. Changing your
            community's visibility to community-wide or public requires that you have also accepted the
            content publishing agreement.

            Accountability: Your actions as a community organizer are logged and auditable by platform
            stewards. Violations of this agreement may result in role changes, community restrictions,
            or account suspension.
          CONTENT
        end
      end

      private

      def ensure_agreement_page_link!(agreement:, page_identifier:, page_title:, page_slug:, template_path:)
        page = find_or_build_agreement_page(
          identifier: page_identifier,
          title: page_title,
          slug: page_slug,
          template_path:
        )

        agreement.update!(page:) if agreement.page != page
      end

      def find_or_build_agreement_page(identifier:, title:, slug:, template_path:) # rubocop:todo Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength
        page = BetterTogether::Page.find_by(identifier:) ||
               BetterTogether::Page.i18n.find_by(slug:) ||
               BetterTogether::Page.i18n.find_by(title:)

        # New agreement pages seed public; an existing page keeps a host's
        # customized privacy (this builder is re-run on every seed).
        page ||= BetterTogether::Page.new(identifier:, privacy: 'public')

        page.assign_attributes(
          platform: Current.platform || BetterTogether::Platform.find_by(host: true) || BetterTogether::Platform.first,
          title:,
          slug:,
          published_at: Time.zone.now,
          protected: true,
          show_title: false
        )
        page.save! if page.new_record? || page.changed?

        ensure_template_block!(page:, template_path:)
        page
      end

      def ensure_template_block!(page:, template_path:)
        template_block = page.template_blocks.detect { |block| block.template_path == template_path }
        return if template_block.present?

        page.page_blocks.create!(
          block: BetterTogether::Content::Template.create!(
            template_path:,
            privacy: 'public',
            css_settings: { container_class: '', css_classes: 'my-4' }
          )
        )
      end
    end
  end
end
