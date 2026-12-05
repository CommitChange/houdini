# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe InsertRefunds do
  include_context :shared_donation_charge_context
  describe ".modern_refund" do
    context :modern_refund_shared do
      include_context "modern refund scenarios"
    end
  end
end
