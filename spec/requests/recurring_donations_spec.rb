# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"

describe RecurringDonationsController, type: :request do
  let(:nonprofit) { create(:nonprofit_base, email: "nonprofit@example.com") }
  let(:supporter) { create(:supporter_base, nonprofit:, name: "Donor", address: "1 Main St") }
  let(:rd) { force_create(:recurring_donation_base, nonprofit:, supporter_id: supporter.id, amount: 1000, donation: force_create(:donation, amount: 1000, supporter:, nonprofit:)) }

  let(:other_nonprofit) { create(:nonprofit_base) }
  let(:other_supporter) { create(:supporter_base, nonprofit: other_nonprofit, name: "Someone Else") }

  describe "PUT update with supporter fields" do
    it "updates the recurring donation's own supporter" do
      put recurring_donation_path(rd), params: {edit_token: rd.edit_token, supporter: {name: "New Name", address: "2 Oak Ave", city: "Oakland"}}, as: :json

      expect(response).to have_http_status(:ok)
      expect(supporter.reload).to have_attributes(name: "New Name", address: "2 Oak Ave", city: "Oakland")
      expect(response.parsed_body["supporter"]["name"]).to eq "New Name"
    end

    it "doesn't update a different supporter when given their id" do
      put recurring_donation_path(rd), params: {edit_token: rd.edit_token, supporter: {id: other_supporter.id, name: "Changed"}}, as: :json

      expect(other_supporter.reload.name).to eq "Someone Else"
    end

    it "only changes the fields the donor's form sends" do
      put recurring_donation_path(rd), params: {edit_token: rd.edit_token, supporter: {name: "New Name", nonprofit_id: other_nonprofit.id, deleted: true}}, as: :json

      expect(supporter.reload).to have_attributes(name: "New Name", nonprofit_id: nonprofit.id, deleted: false)
    end

    it "refuses supporter that isn't a set of fields" do
      put recurring_donation_path(rd), params: {edit_token: rd.edit_token, supporter: "x"}, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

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
