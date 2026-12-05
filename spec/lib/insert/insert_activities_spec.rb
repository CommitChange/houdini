# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe InsertActivities do
  describe ".for_refunds" do
    let(:refund) { create(:refund, :with_payment) }
    let(:payment) { refund.payment }

    subject(:activity) do
      InsertActivities.for_refunds([payment.id])
      Activity.last
    end

    it "creates one activity" do
      expect { InsertActivities.for_refunds([payment.id]) }.to change { Activity.count }.by(1)
    end

    it "creates the activity with the expected attributes" do
      expect(activity).to have_attributes(
        action_type: "created",
        public: false,
        kind: "Refund",
        attachment: payment,
        supporter: payment.supporter,
        nonprofit: payment.nonprofit
      )
      expect(activity.date).to be_within(1.second).of(payment.date)
    end

    it "stores the refund details in json_data" do
      expect(activity.json_data).to include(
        "gross_amount" => -refund.amount,
        "reason" => refund.reason
      )
    end
  end
end
