# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe InsertActivities do
  describe ".for_refunds" do
    shared_context "a refund activity" do
      before { InsertActivities.for_refunds([refund.payment_id]) }

      it "creates one activity" do
        expect(Activity.count).to eq(1)
      end

      it "creates the activity with the expected attributes" do
        payment = refund.payment
        expect(Activity.sole).to have_attributes(
          action_type: "created",
          public: false,
          kind: "Refund",
          attachment: payment,
          supporter: payment.supporter,
          nonprofit: payment.nonprofit
        )
        expect(Activity.sole.date).to be_within(1.second).of(payment.date)
      end

      it "stores the refund details in json_data" do
        expect(Activity.sole.json_data).to include(
          "gross_amount" => -refund.amount,
          "reason" => refund.reason
        )
      end
    end

    context "when the refund has no user" do
      include_context "a refund activity" do
         let(:refund) { create(:refund, :with_payment) }
      end

      it "does not record a user on the activity" do
        expect(Activity.sole.user_id).to be_nil
        expect(Activity.sole.json_data["user_email"]).to be_nil
      end
    end

    context "when the refund has a user" do
      include_context "a refund activity" do
        let(:user) { create(:user) }
        let(:refund) { create(:refund, :with_payment, user_id: user.id) }
      end

      it "records the user on the activity" do
        expect(Activity.sole.user_id).to eq(user.id)
        expect(Activity.sole.json_data["user_email"]).to eq(user.email)
      end
    end
  end
end
