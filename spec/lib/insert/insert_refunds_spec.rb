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
    context "when the charge argument is invalid" do
      context "when charge is nil" do
        it "raises an ArgumentError without calling Stripe or creating records" do
          expect(Stripe::Refund).not_to receive(:create)

          expect {
            InsertRefunds.with_stripe(nil, {amount: 100}.with_indifferent_access)
          }.to raise_error(ArgumentError, "charge must be a Charge, got NilClass")
            .and not_change(Refund, :count)
            .and not_change(Payment, :count)
        end
      end

      context "when charge is a different type" do
        
      end
    end

    context "when the charge has no payment"

    context "when the charge's nonprofit does not exist"

    context "when the amount param is invalid" do
      context "when amount is missing"
      context "when amount is nil"
      context "when amount is a non-numeric string"
      context "when amount is a float"
      context "when amount is zero"
      context "when amount is negative"
    end

    context "when the amount exceeds what can be refunded" do
      context "when amount is greater than the payment's gross amount"
      context "when amount plus previous refunds is greater than the payment's gross amount"
      context "when the payment has already been fully refunded"
    end

    context "when Stripe fails" do
      context "when Stripe::Refund.create raises"

      context "when Stripe::ApplicationFee.retrieve raises"

      context "when Nonprofit#calculate_application_fee_refund raises"

      context "when Stripe::ApplicationFee.create_refund raises"
    end

    context "when saving the refund records fails after Stripe succeeds" do
      context "when Refund.create! raises"
      context "when creating the misc_refund_info raises"
      context "when Payment.create! raises"
      context "when InsertActivities.for_refunds raises"
      context "when saving the refund with its payment raises"
      context "when saving the original payment's refund_total raises"
      context "when queueing the RefundCreatedJob raises"
    end
  end
end
