# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe Nonprofits::RefundsController, type: :request do
  describe "POST /nonprofits/:nonprofit_id/charges/:charge_id/refunds" do
    context "when the refund succeeds" do
      modern_refund_scenarios do
        let(:nonprofit_user) { create(:user_as_nonprofit_associate, nonprofit: nonprofit) }

        def perform_refund
          sign_in nonprofit_user
          post nonprofits_charge_refunds_path(nonprofit_id: nonprofit.id, charge_id: charge.id),
            params: {refund: {amount: amount_to_refund, comment: comment, reason: reason}},
            as: :json
        end

        it "responds with the refund and its payment" do
          expect(response).to have_http_status(:ok)
          expect(response.parsed_body["refund"]["id"]).to eq refund.id
          expect(response.parsed_body["payment"]["id"]).to eq refund_payment.id
        end
      end
    end
  end
end
