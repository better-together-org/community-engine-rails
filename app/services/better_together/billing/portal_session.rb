# frozen_string_literal: true

module BetterTogether
  module Billing
    # What ProcessorAdapter#create_portal_session returns: where to send the person to manage their payment method and
    # see their invoices at the processor (`url`, which must be https). The session is short lived, so it is made when
    # the person asks and never stored.
    PortalSession = Data.define(:url)
  end
end
