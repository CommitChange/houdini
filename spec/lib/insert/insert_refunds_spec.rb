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
    
    context "failures" do 
      context "param validation" do
        context "when payment_id is missing" do
        end

        context "when payment_id is not an integer" do
        end

        context "when stripe_charge_id is missing" do
        end

        context "when stripe_charge_id is not in the ch_ format" do
        end

        context "when amount is missing" do
        end

        context "when amount is not an integer" do
        end

        context "when amount is less than 1" do
        end

        context "when id is missing" do
        end

        context "when id is not an integer" do
        end

        context "when nonprofit_id is missing" do
        end

        context "when nonprofit_id is not an integer" do
        end

        context "when supporter_id is missing" do
        end

        context "when supporter_id is not an integer" do
        end
      end

      context "when the refund params are invalid" do
        context "when amount is missing" do
        end

        context "when amount is not an integer" do
        end

        context "when amount is less than 1" do
        end
      end

      context "when the original payment does not exist" do
      end

      context "when the refund amount is more than what is left to refund" do
        context "when nothing has been refunded yet" do
        end

        context "when part of the payment has already been refunded" do
        end

        context "when the payment has already been fully refunded" do
        end
      end

      # Nothing has been refunded on Stripe yet
      context "when Stripe fails to create the refund" do
      end

      # From here down, the Stripe refund has already been made
      context "when Stripe fails to retrieve the application fee" do
      end

      context "when the nonprofit does not exist" do
      end

      context "when calculating the application fee refund fails" do
      end

      context "when Stripe fails to refund the application fee" do
      end

      # Each of these should roll back the whole Refund.transaction
      context "when saving the refund fails" do
      end

      context "when saving the misc refund info fails" do
      end

      context "when saving the refund payment fails" do
      end

      context "when creating the refund activity fails" do
      end

      context "when linking the refund payment to the refund fails" do
      end

      context "when updating the original payment's refund_total fails" do
      end

      context "when queueing the refund created job fails" do
      end
    end
  end
end
