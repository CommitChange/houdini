# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe InsertRefunds do
  include_context :shared_donation_charge_context
  describe ".modern_refund" do
    include_context "modern refund scenarios" do
      def perform_refund
        InsertRefunds.modern_refund(charge.attributes.with_indifferent_access, {
          amount: amount_to_refund,
          comment: comment,
          reason: reason
        }.with_indifferent_access)
      end
    end
  end
end
