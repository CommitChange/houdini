# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe InsertRefunds do
  describe ".with_stripe" do
    successful_modern_refund_scenarios do
      def perform_refund
        InsertRefunds.with_stripe(charge, {
          amount: amount_to_refund,
          comment: comment,
          reason: reason
        }.with_indifferent_access)
      end
    end
  end

  describe "failures" do
    # Returns the raised error instead of raising it, so the shared examples can call it directly
    def refund_charge(charge, params)
      InsertRefunds.with_stripe(charge, params.with_indifferent_access)
      nil
    rescue => e
      e
    end

    shared_examples "a refund error" do |error, message|
      it "raises #{error}" do
        expect(perform_refund).to be_a(error)
        expect(perform_refund.message).to match(message) if message
      end
    end

    include_context "failed modern refund"

    context "when the charge argument is invalid" do
      context "when charge is nil" do
        subject(:perform_refund) { refund_charge(nil, {amount: 1000}) }

        it_behaves_like "a failed refund", ArgumentError, "charge must be a Charge, got NilClass"
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when charge is a different type" do
        let!(:payment) { create(:payment) }

        subject(:perform_refund) { refund_charge(payment, {amount: 1000}) }

        it_behaves_like "a failed refund", ArgumentError, "charge must be a Charge, got Payment"
        it_behaves_like "a refund that never reaches Stripe"
      end
    end

    context "when the charge's nonprofit does not exist" do
      let!(:charge) { create(:charge_base, :with_payment, :with_nonexistent_nonprofit) }

      subject(:perform_refund) { refund_charge(charge, {amount: 1000}) }

      it_behaves_like "a failed refund", ActiveRecord::RecordNotFound

      it "has already issued the Stripe refund when it fails" do
        expect(perform_refund).to be_a(ActiveRecord::RecordNotFound)

        expect(Stripe::Refund).to have_received(:create)
      end
    end

    context "when amount is a float" do
      let!(:charge) { create(:charge_base, :with_payment) }

      subject(:perform_refund) { refund_charge(charge, {amount: 10.5}) }

      it "raises a ValidationError" do
        pending "ParamValidation's is_integer calls Float#=~, which doesn't exist in Ruby 3.2+, so this raises NoMethodError"

        expect(perform_refund).to be_a(ParamValidation::ValidationError)
        expect(perform_refund.message).to eq "amount should be an integer"
      end
    end
  end
end
