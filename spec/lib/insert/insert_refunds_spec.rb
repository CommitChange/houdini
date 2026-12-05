# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe InsertRefunds do
  include_context :shared_donation_charge_context
  describe ".modern_refund" do
    context :modern_refund_shared do
      include_context "common fee scenarios"
      # before(:each) do
      #   expect_job_queued.with JobTypes::RefundCreatedJob, instance_of(Refund)
      # end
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
                end
              end
            end
          end
        end
      end
    end
  end
end
