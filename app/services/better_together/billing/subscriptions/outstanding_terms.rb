# frozen_string_literal: true

module BetterTogether
  module Billing
    module Subscriptions
      # The one definition of "this subscription has terms its payer still has to accept", whoever renews it: the
      # subscription has not ended and is not set to end, the agreements that apply to it can be accepted, and one of them has not been
      # accepted as it reads now (the checkout's AgreementGate). Nothing is paused or charged differently here.
      module OutstandingTerms
        LIVE_STATUSES = %w[active trialing past_due paused].freeze
        KIND = 'agreement_reacceptance_needed'

        module_function

        def gate(term)
          Checkout::AgreementGate.new(platform: term.platform, purpose: 'subscription', signer: term.payer, purchasables: [term.plan],
                                      payment_method: term.payment_method)
        end

        # The agreements still to accept. A draft or withdrawn agreement cannot be accepted, so nothing is asked for then.
        def for(term)
          checked = gate(term)
          checked.ready? ? checked.missing : []
        end

        # Subscriptions that have not ended and are not set to end (a resumed one counts again), on one platform or all.
        def live(platform = nil)
          table = ::Pay::Subscription.arel_table
          scope = platform ? platform.billing_subscription_terms : SubscriptionTerm.all
          scope.joins(:pay_subscription).where(table[:status].in(LIVE_STATUSES))
               .where(table[:ends_at].eq(nil))
        end

        def live?(term) = live(term.platform).exists?(id: term.id)

        # One notice per person per version of an agreement, however many subscriptions it applies to.
        def notify(term)
          self.for(term).each do |agreement|
            Notifications.deliver(KIND, subject: term, dedupe_key: "reaccept:#{agreement.id}:#{agreement.acceptance_content_digest}")
          end
        end

        # An agreement, its terms or a requirement naming it changed: look again where it applies.
        def agreement_changed(agreement_id)
          AgreementRequirement.where(agreement_id:).distinct.pluck(:platform_id).each do |platform_id|
            NotifyOutstandingTermsJob.perform_later(platform_id)
          end
        end

        # The ids of the person's subscriptions with terms to accept. Asked on every page, so a person with no
        # subscription costs one query and the answer is cached until an agreement or an acceptance changes.
        def pending_ids(person, platform:)
          terms = live(platform).joins(pay_subscription: :customer)
                                .where(pay_customers: { owner_type: BetterTogether::Person.name, owner_id: person.id }).to_a
          return [] if terms.empty?

          Rails.cache.fetch(cache_key(person, platform, terms), expires_in: 10.minutes) do
            terms.select { |term| self.for(term).any? }.map(&:id)
          end
        end

        def cache_key(person, platform, terms)
          changed = [BetterTogether::Agreement, BetterTogether::AgreementTerm, AgreementRequirement].map do |model|
            scope = model.where(platform_id: platform.id)
            [scope.count, scope.maximum(:updated_at)&.utc&.iso8601(6)]
          end
          accepted = BetterTogether::AgreementParticipant.where(participant: person).maximum(:updated_at)&.utc&.iso8601(6)
          ['bt-billing-outstanding-terms', platform.id, person.id, terms.map(&:id).sort, changed, accepted]
        end
      end
    end
  end
end
