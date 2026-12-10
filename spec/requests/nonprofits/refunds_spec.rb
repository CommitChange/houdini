# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe Nonprofits::RefundsController, type: :request do
  describe "POST /nonprofits/:nonprofit_id/charges/:charge_id/refunds" do
    include_context "common fee scenarios"

    # The fee math for every scenario is covered in insert_refunds_spec; one full refund is enough here
    context "when the refund succeeds" do
      include_context "modern refund" do
        let(:amount) { 10000 }
        let(:source) { :visa_card }
        let(:charge_at) { :in_past }
        let(:calculate_fee_result) { 505 }
        let(:refunded_already) { 0 }
        let(:application_fee_refunded_already) { 0 }
        let(:amount_refunded) { 10000 }
        let(:charge_marked_as_refunded) { false }
        let(:calculate_application_fee_refund_result) { 505 }

        let(:nonprofit_user) { create(:user_as_nonprofit_associate, nonprofit: nonprofit) }

        def perform_refund
          sign_in nonprofit_user
          post nonprofits_charge_refunds_path(nonprofit_id: nonprofit.id, charge_id: charge.id),
            params: {refund: {amount: amount_to_refund, comment: comment, reason: reason}},
            as: :json
        end
      end

      it "responds with the refund and its payment" do
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["refund"]["id"]).to eq refund.id
        expect(response.parsed_body["payment"]["id"]).to eq refund_payment.id
        expect(refund.user_id).to eq nonprofit_user.id
      end
    end

    context "when the refund fails" do

      let(:nonprofit) { create(:nonprofit_base) }
      let(:nonprofit_user) { create(:user_as_nonprofit_associate, nonprofit: ) }

      context "because the charge belongs to a different nonprofit" do
        let(:other_payment) {
          other_charge.payment
        }
        let(:other_charge) {
          create(:charge_base, :with_payment)
        }

        before do
          expect(Stripe::Refund).not_to receive(:create)
          sign_in nonprofit_user
          post nonprofits_charge_refunds_path(nonprofit_id: nonprofit.id, charge_id: other_charge.id),
            params: {refund: {amount: 10000, comment: "comment", reason: "duplicate"}},
            as: :json
        end

        it "responds with not found and creates no refund" do
          expect(response).to have_http_status(:not_found)
          expect(Refund.count).to eq 0
          expect(other_payment.reload.refund_total).to eq 0
        end
      end
    end
  end
end
