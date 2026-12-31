# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"
describe NonprofitsController, type: :request do
  let(:nonprofit) { create(:nonprofit_base, :with_default_billing_subscription) }
  let(:user) { create(:user_as_nonprofit_associate, nonprofit: nonprofit) }

  # without this, the nonprofit's pages for payments won't load properly
  let!(:current_fee_era) { create(:fee_era_with_no_end) }

  describe "#show" do
    before(:each) do
      nonprofit.update(published: true) # if we don't, the nonprofit is not visitable unless logged in
    end
    it "loads properly" do
      get "/nonprofits/#{nonprofit.id}"
      expect(response).to have_http_status(:success)
    end

    describe "use_slipflow checkbox" do
      let(:checkbox) { Nokogiri::HTML(response.body).at_css("input[type=checkbox][name='nonprofit[use_slipflow]']") }

      it "is hidden from a nonprofit admin" do
        sign_in create(:user_as_nonprofit_admin, nonprofit:)
        get "/nonprofits/#{nonprofit.id}"
        expect(response).to have_http_status(:success)
        expect(checkbox).to be_nil
      end

      it "is unchecked for a super admin when off" do
        sign_in create(:user_as_super_admin)
        get "/nonprofits/#{nonprofit.id}"
        expect(checkbox).to be_present
        expect(checkbox["checked"]).to be_nil
      end

      it "shows a super admin the saved value when the cached nonprofit is stale" do
        Nonprofit.find_via_cached_id(nonprofit.id)
        nonprofit.update_column(:use_slipflow, true)
        sign_in create(:user_as_super_admin)
        get "/nonprofits/#{nonprofit.id}"
        expect(checkbox["checked"]).to be_present
      end
    end
  end

  describe "#dashboard" do
    it "loads properly" do
      sign_in user
      get "/nonprofits/#{nonprofit.id}/dashboard"
      expect(response).to have_http_status(:success)
    end
  end

  describe "#dashboard_metrics" do
    it "loads properly" do
      sign_in user
      get "/nonprofits/#{nonprofit.id}/dashboard_metrics", params: {format: :json}
      expect(response).to have_http_status(:success)
    end
  end

  describe "#donate" do
    it "allows being put into a frame by not setting X-Frame-Options header" do
      get "/nonprofits/#{nonprofit.id}/donate"
      expect(response).to have_http_status(:success)
      expect(response.headers).to_not include "X-Frame-Options"
    end
  end

  describe "#btn" do
    it "allows being put into a frame by not setting X-Frame-Options header" do
      get "/nonprofits/#{nonprofit.id}/btn"
      expect(response).to have_http_status(:success)
      expect(response.headers).to_not include "X-Frame-Options"
    end
  end

  describe "#profile_todos" do
    context "not logged in" do
      it "is unauthorized" do
        get "/nonprofits/#{nonprofit.id}/profile_todos"
        expect(response).to have_http_status 302
      end
    end

    context "logged in" do
      before(:each) { sign_in user }
      it "returns the proper json" do
        get "/nonprofits/#{nonprofit.id}/profile_todos"
        expect(JSON.parse(response.body)).to eq({
          "has_logo" => false,
          "has_background" => false,
          "has_summary" => false,
          "has_image" => false,
          "has_highlight" => false,
          "has_services" => false
        })
      end
    end
  end

  describe "#update" do
    let(:nonprofit_admin) { create(:user_as_nonprofit_admin, nonprofit:) }
    let(:nonprofit_associate) { user }

    it "updates permitted attributes" do
      sign_in nonprofit_associate
      put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", tagline: "New tagline", categories: ["Education", "Animals"], achievements: ["One", "Two"]}}
      expect(response).to have_http_status(:success)
      expect(nonprofit.reload).to have_attributes(
        name: "New Name",
        tagline: "New tagline",
        categories: ["Education", "Animals"],
        achievements: ["One", "Two"]
      )
    end

    it "does not update unpermitted attributes" do
      sign_in nonprofit_associate
      expect {
        put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", houid: "np_hacked"}}
      }.to_not change { nonprofit.reload.houid }
    end

    describe "attributes that were previously mass-assignable" do
      before { nonprofit.update_column(:stripe_account_id, "acct_original") }

      it "does not let a nonprofit associate change stripe_account_id" do
        sign_in nonprofit_associate
        expect {
          put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", stripe_account_id: "acct_attacker"}}
        }.to_not change { nonprofit.reload.stripe_account_id }.from("acct_original")
        expect(response).to have_http_status(:success)
        expect(nonprofit.reload.name).to eq "New Name"
      end

      it "does not let a nonprofit admin change stripe_account_id" do
        sign_in nonprofit_admin
        expect {
          put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", stripe_account_id: "acct_attacker"}}
        }.to_not change { nonprofit.reload.stripe_account_id }.from("acct_original")
        expect(response).to have_http_status(:success)
      end

      it "does not let a nonprofit associate change city_slug or state_code_slug" do
        sign_in nonprofit_associate
        expect {
          put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", city_slug: "hijacked-city", state_code_slug: "zz"}}
        }.to_not change { nonprofit.reload.attributes.slice("city_slug", "state_code_slug") }
        expect(response).to have_http_status(:success)
      end
    end

    it "does not let a nonprofit associate change require_two_factor" do
      sign_in nonprofit_associate
      expect {
        put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", require_two_factor: true}}
      }.to_not change { nonprofit.reload.require_two_factor }
    end

    it "lets a nonprofit admin change require_two_factor" do
      sign_in nonprofit_admin
      put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {require_two_factor: true}}
      expect(response).to have_http_status(:success)
      expect(nonprofit.reload).to have_attributes(require_two_factor: true)
    end

    it "lets a super admin change require_two_factor" do
      sign_in create(:user_as_super_admin)
      put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {require_two_factor: true}}
      expect(response).to have_http_status(:success)
      expect(nonprofit.reload).to have_attributes(require_two_factor: true)
    end

    context "when the user is a nonprofit admin of a different nonprofit (this shouldn't be normally possible but weird things happen)" do
      let(:other_nonprofit) { create(:nonprofit_base) }

      it "rejects a user with no role on this nonprofit" do
        sign_in create(:user_as_nonprofit_admin, nonprofit: other_nonprofit)
        expect {
          put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", require_two_factor: true}}
        }.to_not change { nonprofit.reload.attributes.slice("name", "require_two_factor") }
        expect(response).to have_http_status(302)
      end

      it "does not let them change require_two_factor when they are only an associate of this nonprofit" do
        user = create(:user_as_nonprofit_associate, nonprofit: nonprofit)
        user.roles.create!(name: "nonprofit_admin", host: other_nonprofit)
        sign_in user
        expect {
          put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", require_two_factor: true}}
        }.to_not change { nonprofit.reload.require_two_factor }
        expect(response).to have_http_status(:success)
        expect(nonprofit.reload.name).to eq "New Name"
      end
    end

    describe "super admin only attributes" do
      let(:super_admin) { create(:user_as_super_admin) }
      let(:restricted_params) { {vetted: true, latitude: 44.97, longitude: -93.26, referrer: "someone"} }

      it "are ignored for a nonprofit admin" do
        sign_in nonprofit_admin
        put nonprofit_path(nonprofit, format: :json), params: {nonprofit: restricted_params.merge(name: "New Name")}
        expect(response).to have_http_status(:success)
        expect(nonprofit.reload).to have_attributes(
          name: "New Name",
          vetted: be_falsey,
          latitude: nil,
          longitude: nil,
          referrer: nil
        )
      end

      it "are updated for a super admin" do
        sign_in super_admin
        put nonprofit_path(nonprofit, format: :json), params: {nonprofit: restricted_params}
        expect(response).to have_http_status(:success)
        expect(nonprofit.reload).to have_attributes(
          vetted: true,
          latitude: 44.97,
          longitude: -93.26,
          referrer: "someone"
        )
      end
    end

    describe "use_slipflow" do
      def update_use_slipflow(value)
        put nonprofit_path(nonprofit, format: :json), params: {nonprofit: {name: "New Name", use_slipflow: value}}
      end

      context "as a super admin" do
        before { sign_in create(:user_as_super_admin) }

        it "turns on" do
          expect { update_use_slipflow("1") }.to change { nonprofit.reload.use_slipflow }.from(false).to(true)
          expect(response).to have_http_status(:success)
        end

        it "turns off" do
          nonprofit.update!(use_slipflow: true)
          expect { update_use_slipflow("0") }.to change { nonprofit.reload.use_slipflow }.from(true).to(false)
          expect(response).to have_http_status(:success)
        end

        it "turns off when the cached nonprofit already says off" do
          Nonprofit.find_via_cached_id(nonprofit.id)
          nonprofit.update_column(:use_slipflow, true)
          expect { update_use_slipflow("0") }.to change { nonprofit.reload.use_slipflow }.from(true).to(false)
        end
      end

      it "is ignored for a nonprofit admin" do
        sign_in nonprofit_admin
        expect { update_use_slipflow("1") }.to_not change { nonprofit.reload.use_slipflow }.from(false)
        expect(nonprofit.name).to eq "New Name"
      end

      it "is ignored for a nonprofit associate" do
        sign_in nonprofit_associate
        expect { update_use_slipflow("1") }.to_not change { nonprofit.reload.use_slipflow }.from(false)
        expect(nonprofit.name).to eq "New Name"
      end

      it "is refused for a super associate" do
        sign_in create(:user, roles: [build(:role, name: "super_associate")])
        expect { update_use_slipflow("1") }.to_not change { nonprofit.reload.attributes.slice("name", "use_slipflow") }
        expect(response).to have_http_status(302)
      end

      it "is refused when signed out" do
        expect { update_use_slipflow("1") }.to_not change { nonprofit.reload.attributes.slice("name", "use_slipflow") }
        expect(response).to have_http_status(302)
      end
    end
  end
end
