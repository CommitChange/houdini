# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe RecurringDonationsController, type: :request do
  let(:nonprofit) { create(:nonprofit_base, email: "nonprofit@example.com") }
  let(:supporter) { create(:supporter_base, nonprofit:, name: "Donor", address: "1 Main St") }
  let(:rd) { force_create(:recurring_donation_base, nonprofit:, supporter_id: supporter.id, amount: 1000, donation: force_create(:donation, amount: 1000, supporter:, nonprofit:)) }

  describe "edit token" do
    let(:rd_without_token) do
      force_create(:recurring_donation_base, nonprofit:, supporter_id: supporter.id, amount: 1000, edit_token: nil, donation: force_create(:donation, amount: 1000, supporter:, nonprofit:))
    end

    it "refuses edit without a token when the recurring donation has none" do
      get edit_recurring_donation_path(rd_without_token)

      expect(response).to redirect_to(root_url)
    end

    it "refuses update without a token when the recurring donation has none" do
      put recurring_donation_path(rd_without_token), params: {paydate: 10}, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(rd_without_token.reload.paydate).not_to eq 10
    end

    it "refuses destroy without a token when the recurring donation has none" do
      delete recurring_donation_path(rd_without_token), as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(rd_without_token.reload.active).to be true
    end

    it "refuses update_amount without a token when the recurring donation has none" do
      put update_amount_recurring_donation_path(rd_without_token), params: {amount: 2000}, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(rd_without_token.reload.amount).to eq 1000
    end

    it "opens edit with the right token" do
      create(:fee_era_with_no_end)
      get edit_recurring_donation_path(rd, t: rd.edit_token)

      expect(response).to have_http_status(:ok)
    end

    it "cancels with the right token" do
      create(:automated_user)
      delete recurring_donation_path(rd), params: {edit_token: rd.edit_token}, as: :json

      expect(response).to have_http_status(:ok)
      expect(rd.reload.active).to be false
    end

    it "refuses update with the wrong token" do
      put recurring_donation_path(rd), params: {edit_token: "wrong", paydate: 10}, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "refuses destroy for an unknown recurring donation" do
      delete recurring_donation_path(id: 0), params: {edit_token: "anything"}, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
