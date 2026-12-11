# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe Nonprofits::RefundsController, type: :request do
  describe "POST /nonprofits/:nonprofit_id/charges/:charge_id/refunds" do
    include_context "Stripe::Source doubles"

    # The fee math for every scenario is covered in insert_refunds_spec; one full refund is enough here
    context "when the refund succeeds" do
      include_context "successful modern refund" do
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
      end

      it "properly records the user who issued the refund" do 
        expect(response).to have_http_status(:ok)
        expect(refund.user_id).to eq nonprofit_user.id
      end
    end

    context "when the refund fails" do
      def refund_charge(charge, params)
        sign_in create(:user_as_nonprofit_associate, nonprofit: charge.nonprofit)
        post nonprofits_charge_refunds_path(nonprofit_id: charge.nonprofit_id, charge_id: charge.id),
          params: {refund: params},
          as: :json
      end

      shared_examples "a refund error" do |error, message|
        it "renders #{error} as an error response" do
          perform_refund

          expect(response).to have_http_status((error <= ParamValidation::ValidationError) ? :unprocessable_entity : :internal_server_error)
          expect(response.parsed_body["error"]).to match(message) if message
        end
      end

      include_context "failed modern refund"
    end

    # The controller scopes the charge lookup to current_nonprofit; that scoping is the only thing
    # stopping a nonprofit user from refunding another nonprofit's charge
    context "when the charge belongs to another nonprofit" do
      let!(:own_charge) { create(:charge_base, :with_payment) }
      let!(:other_charge) { create(:charge_base, :with_payment) }
      let(:nonprofit_user) { create(:user_as_nonprofit_associate, nonprofit: own_charge.nonprofit) }

      before do
        allow(Stripe::Refund).to receive(:create)

        sign_in nonprofit_user
        post nonprofits_charge_refunds_path(nonprofit_id: own_charge.nonprofit_id, charge_id: other_charge.id),
          params: {refund: {amount: 1000}},
          as: :json
      end

      it "uses charges from different nonprofits" do
        expect(other_charge.nonprofit_id).not_to eq own_charge.nonprofit_id
      end

      it "responds with not found" do
        expect(response).to have_http_status(:not_found)
      end

      it "does not refund the charge" do
        expect(Refund.where(charge: other_charge)).to be_empty
        expect(other_charge.payment.reload.refund_total.to_i).to eq 0
      end

      it "does not call Stripe" do
        expect(Stripe::Refund).not_to have_received(:create)
      end
    end
  end
end
