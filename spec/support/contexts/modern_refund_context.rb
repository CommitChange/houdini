# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later

# Exercises InsertRefunds.modern_refund for a single charge/refund scenario.
#
# Requires :shared_donation_charge_context (for supporter and nonprofit) and
# "Stripe::Source doubles" (for the card doubles named by `source`).
#
# The including group must define perform_refund, which makes the refund call.
# It runs after the Stripe expectations are set up, and its return value is
# available as refund_result:
#
#   def perform_refund
#     InsertRefunds.modern_refund(charge.attributes.with_indifferent_access,
#       {amount: amount_to_refund, comment: comment, reason: reason}.with_indifferent_access)
#   end
#
# Every input must be provided as a let in the include_context block:
#
#   include_context "modern refund" do
#     let(:amount) { 10000 }                                  # charge amount
#     let(:source) { :visa_card }                             # name of a Stripe::Source double
#     let(:charge_at) { :in_past }                            # :in_past, :now (or nil) or :in_future
#     let(:calculate_fee_result) { 505 }                      # application fee on the charge
#     let(:calculate_stripe_fee_result) { 250 }               # (optional) Stripe's fee on the charge
#     let(:refunded_already) { 0 }                            # refund_total before this refund
#     let(:application_fee_refunded_already) { 0 }            # app fee refunded before this refund
#     let(:amount_refunded) { 10000 }                         # amount of this refund
#     let(:charge_marked_as_refunded) { false }               # Stripe's charge.refunded after the refund
#     let(:calculate_application_fee_refund_result) { 505 }   # app fee to refund for this refund
#   end
RSpec.shared_context "modern refund" do
  include_context :shared_donation_charge_context
  let(:transaction) {
    Transaction.create(
      supporter: original_payment.supporter,
      transaction_assignments: [TransactionAssignment.new(
        assignable: ModernDonation.new(amount: amount, legacy_donation: original_donation)
      )],
      subtransaction: Subtransaction.new(
        subtransaction_payments: [
          SubtransactionPayment.new(
            legacy_payment: charge.payment,
            paymentable: StripeTransactionCharge.new
          )
        ],
        subtransactable: StripeTransaction.new(
          amount: amount
        )
      )
    )
  }

  let(:original_donation) {
    force_create(:donation, payment: original_payment, amount: amount,
      supporter: original_payment.supporter,
      nonprofit: original_payment.nonprofit)
  }

  let(:original_payment) {
    force_create(:payment,
      gross_amount: amount,
      refund_total: beginning_refund_total,
      net_amount: amount,
      fee_total: 0,
      supporter: supporter,
      nonprofit: nonprofit,
      date: Time.current)
  }

  # this logic is mostly duplicated with `at` in spec/support/contexts/common_fee_scenarios.rb. We should combine at some point.
  let(:charge_created_at) do
    case charge_at
    when :now, nil
      Time.current
    when :in_past
      Time.new(2000, 1, 1)
    when :in_future
      Time.new(2022, 1, 1)
    else
      raise ArgumentError, "unknown charge_at: #{charge_at.inspect}"
    end
  end

  let(:charge) {
    force_create(:charge,
      amount: 10000,
      stripe_charge_id: "ch_test",
      payment_id: original_payment.id,
      nonprofit_id: nonprofit.id,
      supporter_id: supporter.id,
      created_at: charge_created_at)
  }

  let(:reason) { "duplicate" }
  let(:comment) { "comment" }

  let(:stripe_app_fee_refund) { Stripe::ApplicationFeeRefund.construct_from({amount: amount_of_fees_to_refund, id: "app_fee_refund_1"}) }
  let(:stripe_charge) do
    Stripe::Charge.construct_from({
      id: charge.stripe_charge_id,
      amount: amount,
      source: send(source),
      application_fee: "app_fee_1",
      created: charge.created_at.to_i,
      refunded: charge_marked_as_refunded
    })
  end
  let(:stripe_refund) { Stripe::Refund.construct_from({id: "refund_1", amount: amount_to_refund, charge: stripe_charge}) }
  let(:stripe_application_fee) do
    Stripe::ApplicationFee.construct_from({
      id: "app_fee_1",
      amount: calculate_fee_result,
      amount_refunded: application_fee_refunded_already
    })
  end

  let(:refund) { Refund.last }
  let(:refund_payment) { refund.payment }
  let(:misc_refund_info) { refund.misc_refund_info }

  let(:amount_of_fees_to_refund) { calculate_application_fee_refund_result }
  let(:amount_to_refund) { amount_refunded }
  let(:beginning_refund_total) { refunded_already }
  let(:ending_refund_total) { amount_to_refund + beginning_refund_total }

  before(:each) do
    expect(Stripe::Refund).to receive(:create).with(
      {
        "amount" => amount_to_refund,
        "charge" => charge.stripe_charge_id,
        "reason" => reason,
        "reverse_transfer" => true,
        :expand => ["charge"]
      },
      {stripe_version: "2019-09-09"}
    ).and_return(stripe_refund)

    expect(Stripe::ApplicationFee).to receive(:retrieve).with(
      {id: stripe_application_fee.id},
      {stripe_version: "2019-09-09"}
    ).and_return(stripe_application_fee)

    if amount_of_fees_to_refund > 0
      expect(Stripe::ApplicationFee).to receive(:create_refund).with(
        stripe_application_fee.id,
        {amount: amount_of_fees_to_refund},
        {stripe_version: "2019-09-09"}
      ).and_return(stripe_app_fee_refund)
    else
      expect(Stripe::ApplicationFee).not_to receive(:create_refund)
    end
    expect(InsertActivities).to receive(:for_refunds)

    expect_job_queued.with JobTypes::RefundCreatedJob, instance_of(Refund)

    transaction
  end

  # The including group defines perform_refund; its return value is available
  # to examples as refund_result.
  let!(:refund_result) { perform_refund }

  it "has an accurate refund_payment" do
    expect(refund_payment.gross_amount).to eq(-amount_to_refund)
    expect(refund_payment.fee_total).to eq amount_of_fees_to_refund
    expect(refund_payment.net_amount).to eq(-amount_to_refund + amount_of_fees_to_refund)
    expect(refund_payment.kind).to eq "Refund"
  end

  it "has an accurate original_payment" do
    original_payment.reload

    expect(original_payment.refund_total).to eq ending_refund_total
  end

  it "has an accurate refund" do
    expect(refund.amount).to eq amount_to_refund
    expect(refund.comment).to eq comment
    expect(refund.reason).to eq reason
  end

  it "has an accurate misc_refund_info" do
    expect(misc_refund_info.is_modern).to eq true
    if amount_of_fees_to_refund > 0
      expect(misc_refund_info.stripe_application_fee_refund_id).to eq stripe_app_fee_refund.id
    else
      expect(misc_refund_info.stripe_application_fee_refund_id).to be_nil
    end
  end
end

# Runs the "modern refund" context for every scenario in "common fee scenarios".
# The block is evaluated inside each scenario's group, so it can define
# perform_refund, extra lets and extra examples:
#
#   modern_refund_scenarios do
#     def perform_refund
#       ...
#     end
#
#     it "does something else" do
#       ...
#     end
#   end
module ModernRefundScenarios
  def modern_refund_scenarios(&block)
    include_context "common fee scenarios"
    SCENARIOS.each do |example|
      context "when charge is #{example[:at]}" do
        context "for #{example[:source]}" do
          example[:refunds].each do |refund_ex|
            context "with following inputs #{refund_ex}" do
              include_context "modern refund" do
                let(:amount) { example[:amount] }
                let(:source) { example[:source] }
                let(:charge_at) { example[:at] }
                let(:calculate_fee_result) { example[:calculate_fee_result] }
                let(:calculate_stripe_fee_result) { example[:calculate_stripe_fee_result] }
                let(:refunded_already) { refund_ex[:refunded_already] }
                let(:application_fee_refunded_already) { refund_ex[:application_fee_refunded_already] }
                let(:amount_refunded) { refund_ex[:amount_refunded] }
                let(:charge_marked_as_refunded) { refund_ex[:charge_marked_as_refunded] }
                let(:calculate_application_fee_refund_result) { refund_ex[:calculate_application_fee_refund_result] }

                class_exec(&block) if block
              end
            end
          end
        end
      end
    end
  end
end

RSpec.configure do |config|
  config.extend ModernRefundScenarios
end
