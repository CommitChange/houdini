# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later

# Exercises the ways a modern refund of a Charge can fail, for anything that refunds
# through InsertRefunds.with_stripe. Each case checks that the failure surfaces the
# right error, creates no refund records and, where relevant, never reaches Stripe.
#
# The including group must define, before including this context:
#
#   # Makes the refund call. params is a plain Hash, e.g. {amount: 1000}.
#   # It must not raise: a caller that raises on failure should rescue and return the error.
#   def refund_charge(charge, params)
#     InsertRefunds.with_stripe(charge, params.with_indifferent_access)
#     nil
#   rescue => e
#     e
#   end
#
#   # How the failure surfaces to the caller: a returned error, an error response, etc.
#   shared_examples "a refund error" do |error, message|
#     it "fails with #{error}" do
#       expect(perform_refund).to be_a(error)
#     end
#   end
#
# The shared examples "a failed refund" and "a refund that never reaches Stripe" are
# available to the including group for its own extra cases. They expect a
# subject(:perform_refund).
RSpec.shared_context "failed modern refund" do
  before do
    stripe_charge = Stripe::Charge.construct_from({id: "ch_test", amount: 10000, application_fee: "app_fee_1"})
    stripe_refund = Stripe::Refund.construct_from({id: "refund_1", amount: 1000, charge: stripe_charge})
    stripe_application_fee = Stripe::ApplicationFee.construct_from({id: "app_fee_1", amount: 505, amount_refunded: 0})
    stripe_app_fee_refund = Stripe::ApplicationFeeRefund.construct_from({id: "app_fee_refund_1", amount: 50})

    allow(Stripe::Refund).to receive(:create).and_return(stripe_refund)
    allow(Stripe::ApplicationFee).to receive(:retrieve).and_return(stripe_application_fee)
    allow(FeeEra).to receive(:calculate_application_fee_refund).and_return(50)
    allow(Stripe::ApplicationFee).to receive(:create_refund).and_return(stripe_app_fee_refund)
    allow(InsertActivities).to receive(:for_refunds)
    allow(JobQueue).to receive(:queue)
  end

  shared_examples "a failed refund" do |error, message|
    it_behaves_like "a refund error", error, message

    it "creates no refund database records and leaves the refund total unchanged" do
      expect { perform_refund }
        .to not_change(Refund, :count)
        .and not_change(MiscRefundInfo, :count)
        .and not_change(Payment, :count)
        .and not_change { Payment.pluck(:refund_total) }
    end
  end

  shared_examples "a refund that never reaches Stripe" do
    it "does not call Stripe" do
      perform_refund

      expect(Stripe::Refund).not_to have_received(:create)
    end
  end

  context "when the charge has no payment" do
    let!(:charge) { create(:charge_base) }

    subject(:perform_refund) { refund_charge(charge, {amount: 1000}) }

    it_behaves_like "a failed refund", NoMethodError, /refund_total/
    it_behaves_like "a refund that never reaches Stripe"
  end

  context "with a valid charge" do
    let!(:charge) { create(:charge_base, :with_payment) }

    context "when the amount param is invalid" do
      context "when amount is missing" do
        subject(:perform_refund) { refund_charge(charge, {}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, /amount is required/
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when amount is nil" do
        subject(:perform_refund) { refund_charge(charge, {amount: nil}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, /amount is required/
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when amount is an integer string (this is somewhat incorrect behavior but we want to make sure it doesn't change)" do
        subject(:perform_refund) { refund_charge(charge, {amount: "1000"}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, /amount must be at least 1/
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when amount is a non-numeric string" do
        subject(:perform_refund) { refund_charge(charge, {amount: "abc"}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, /amount should be an integer/
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when amount is zero" do
        subject(:perform_refund) { refund_charge(charge, {amount: 0}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, "amount must be at least 1"
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when amount is negative" do
        subject(:perform_refund) { refund_charge(charge, {amount: -100}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, "amount must be at least 1"
        it_behaves_like "a refund that never reaches Stripe"
      end
    end

    context "when the amount exceeds what can be refunded" do
      context "when amount is greater than the payment's gross amount" do
        subject(:perform_refund) { refund_charge(charge, {amount: 10001}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, /can't be more than the \$100 left to refund/
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when amount plus previous refunds is greater than the payment's gross amount" do
        before { charge.payment.update!(refund_total: 5000) }

        subject(:perform_refund) { refund_charge(charge, {amount: 5001}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, /can't be more than the \$50 left to refund/
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when the payment has already been fully refunded" do
        before { charge.payment.update!(refund_total: 10000) }

        subject(:perform_refund) { refund_charge(charge, {amount: 1}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, /can't be more than the \$0 left to refund/
        it_behaves_like "a refund that never reaches Stripe"
      end

      context "when more than the payment's gross amount has already been refunded" do
        before { charge.payment.update!(refund_total: 10500) }

        subject(:perform_refund) { refund_charge(charge, {amount: 1}) }

        it_behaves_like "a failed refund", ParamValidation::ValidationError, /can't be more than the \$0 left to refund/
        it_behaves_like "a refund that never reaches Stripe"
      end
    end

    context "when Stripe fails" do
      subject(:perform_refund) { refund_charge(charge, {amount: 1000}) }

      context "when Stripe::Refund.create raises" do
        before { allow(Stripe::Refund).to receive(:create).and_raise(Stripe::InvalidRequestError.new("already refunded", "charge")) }

        it_behaves_like "a failed refund", Stripe::InvalidRequestError, "already refunded"

        it "does not look up the application fee" do
          perform_refund

          expect(Stripe::ApplicationFee).not_to have_received(:retrieve)
        end
      end

      context "when Stripe::ApplicationFee.retrieve raises" do
        before { allow(Stripe::ApplicationFee).to receive(:retrieve).and_raise(Stripe::APIConnectionError.new("connection failed")) }

        it_behaves_like "a failed refund", Stripe::APIConnectionError, "connection failed"

        it "does not refund the application fee" do
          perform_refund

          expect(Stripe::ApplicationFee).not_to have_received(:create_refund)
        end
      end

      context "when calculating the application fee refund raises" do
        before { allow(FeeEra).to receive(:calculate_application_fee_refund).and_raise("fee calculation failed") }

        it_behaves_like "a failed refund", RuntimeError, "fee calculation failed"

        it "does not refund the application fee" do
          perform_refund

          expect(Stripe::ApplicationFee).not_to have_received(:create_refund)
        end
      end

      context "when Stripe::ApplicationFee.create_refund raises" do
        before { allow(Stripe::ApplicationFee).to receive(:create_refund).and_raise(Stripe::StripeError.new("fee refund failed")) }

        it_behaves_like "a failed refund", Stripe::StripeError, "fee refund failed"
      end
    end

    context "when saving the refund fails after Stripe succeeds" do
      subject(:perform_refund) { refund_charge(charge, {amount: 1000}) }

      context "when Refund.create! raises" do
        before { allow(Refund).to receive(:create!).and_raise(ActiveRecord::RecordNotSaved, "refund not saved") }

        it_behaves_like "a failed refund", ActiveRecord::RecordNotSaved, "refund not saved"
      end

      context "when Payment.create! raises" do
        before { allow(Payment).to receive(:create!).and_raise(ActiveRecord::RecordNotSaved, "payment not saved") }

        it_behaves_like "a failed refund", ActiveRecord::RecordNotSaved, "payment not saved"
      end

      context "when InsertActivities.for_refunds raises" do
        before { allow(InsertActivities).to receive(:for_refunds).and_raise("activities failed") }

        it_behaves_like "a failed refund", RuntimeError, "activities failed"
      end

      # Queueing is the last step, so this shows the whole transaction is rolled back
      context "when queueing the RefundCreatedJob raises" do
        before { allow(JobQueue).to receive(:queue).and_raise("queue unavailable") }

        it_behaves_like "a failed refund", RuntimeError, "queue unavailable"
      end
    end
  end
end
