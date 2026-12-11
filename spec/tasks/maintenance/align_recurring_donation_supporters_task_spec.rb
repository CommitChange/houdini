# frozen_string_literal: true

require "rails_helper"

module Maintenance
  RSpec.describe AlignRecurringDonationSupportersTask do
    let(:nonprofit) { create(:nonprofit_base) }
    let(:supporter) { create(:supporter_base, nonprofit:) }
    let(:other_supporter) { create(:supporter_base, nonprofit:) }

    def recurring_donation(rd_supporter_id:, donation_supporter:)
      force_create(:recurring_donation_base, nonprofit:, supporter_id: rd_supporter_id, amount: 1000,
        donation: force_create(:donation, amount: 1000, supporter: donation_supporter, nonprofit:))
    end

    let!(:mismatched) { recurring_donation(rd_supporter_id: other_supporter.id, donation_supporter: supporter) }
    let!(:missing_supporter_id) { recurring_donation(rd_supporter_id: nil, donation_supporter: supporter) }
    let!(:matching) { recurring_donation(rd_supporter_id: supporter.id, donation_supporter: supporter) }

    describe "#collection" do
      it "returns only recurring donations whose supporter differs from their donation's" do
        expect(described_class.collection).to contain_exactly(mismatched, missing_supporter_id)
      end
    end

    describe "#process" do
      it "sets the recurring donation's supporter to the donation's supporter" do
        described_class.process(mismatched)

        expect(mismatched.reload.supporter_id).to eq supporter.id
      end

      it "leaves nothing to fix afterwards" do
        described_class.collection.each { |rd| described_class.process(rd) }

        expect(described_class.collection).to be_empty
        expect(matching.reload.supporter_id).to eq supporter.id
      end
    end
  end
end
