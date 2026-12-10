# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe InsertRefunds do
  describe ".with_stripe" do
    successful_modern_refund_scenarios do
      def perform_refund
        InsertRefunds.with_stripe(charge.attributes.with_indifferent_access, {
          amount: amount_to_refund,
          comment: comment,
          reason: reason
        }.with_indifferent_access)
      end
    end
  end
end
