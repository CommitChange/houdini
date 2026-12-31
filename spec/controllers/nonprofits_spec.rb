# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
require "rails_helper"
require "controllers/support/shared_user_context"

describe NonprofitsController, type: :controller do
  describe "authorization" do
    include_context :shared_user_context
    describe "rejects unauthorized users" do
      describe "update" do
        include_context :open_to_np_associate, :put, :update, id: :__our_np
      end

      describe "dashboard" do
        include_context :open_to_np_associate, :get, :dashboard, id: :__our_np, without_json_view: true
      end

      describe "dashboard_metrics" do
        include_context :open_to_np_associate, :get, :dashboard_metrics, id: :__our_np
      end

      describe "recurring_donation_stats" do
        include_context :open_to_np_associate, :get, :recurring_donation_stats, id: :__our_np
      end

      describe "profile_todos" do
        include_context :open_to_np_associate, :get, :profile_todos, id: :__our_np
      end

      describe "dashboard_todos" do
        include_context :open_to_np_associate, :get, :dashboard_todos, id: :__our_np
      end

      describe "payment_history" do
        include_context :open_to_np_associate, :get, :payment_history, id: :__our_np
      end

      describe "destroy" do
        include_context :open_to_super_admin, :delete, :destroy, id: :__our_np
      end
    end

    describe "open to all" do
      describe "show" do
        include_context :open_to_all, :get, :show, id: :__our_np, without_json_view: true
      end

      describe "btn" do
        include_context :open_to_all, :get, :btn, id: :__our_np, without_json_view: true
      end

      describe "supporter_form" do
        include_context :open_to_all, :get, :supporter_form, id: :__our_np, without_json_view: true
      end

      describe "custom_supporter" do
        include_context :open_to_all, :post, :custom_supporter, id: :__our_np
      end

      describe "donate" do
        include_context :open_to_all, :get, :donate, id: :__our_np, without_json_view: true
      end

      describe "search" do
        include_context :open_to_all, :get, :search
      end
    end
  end

  describe "update permitted params" do
    let(:nonprofit) { create(:nonprofit_base) }
    let(:params) { {id: nonprofit.id, nonprofit: {name: "New Name"}} }

    let(:base_attributes) {
      [
        {achievements: []},
        :address,
        :autocomplete_supporter_address,
        :background_image,
        :blog,
        :brand_color,
        :brand_font,
        :card_failure_message_bottom,
        :card_failure_message_top,
        {categories: []},
        :city,
        :ein,
        :email,
        :facebook,
        :full_description,
        :hide_activity_feed,
        :hide_main_image,
        :instagram,
        :logo,
        :main_image,
        :name,
        :no_anon,
        :phone,
        :published,
        :remove_background_image,
        :slug,
        :state_code,
        :statement,
        :summary,
        :tagline,
        :thank_you_note,
        :timezone,
        :twitter,
        :website,
        :youtube,
        :zip_code
      ]
    }

    let(:super_admin_only_attributes) {
      [
        :latitude,
        :longitude,
        :referrer,
        :use_slipflow,
        :vetted
      ]
    }

    describe "as a nonprofit associate" do
      before { sign_in create(:user_as_nonprofit_associate, nonprofit:) }

      it { is_expected.to permit(*base_attributes).for(:update, verb: :put, params:).on(:nonprofit) }

      [:require_two_factor, :vetted, :latitude, :longitude, :referrer, :use_slipflow, :verification_status].each do |attr|
        it { is_expected.not_to permit(attr).for(:update, verb: :put, params:).on(:nonprofit) }
      end
    end

    describe "as a nonprofit admin" do
      before { sign_in create(:user_as_nonprofit_admin, nonprofit:) }

      it { is_expected.to permit(*base_attributes, :require_two_factor).for(:update, verb: :put, params:).on(:nonprofit) }

      [:vetted, :latitude, :longitude, :referrer, :use_slipflow, :verification_status].each do |attr|
        it { is_expected.not_to permit(attr).for(:update, verb: :put, params:).on(:nonprofit) }
      end
    end

    describe "as a super admin" do
      before { sign_in create(:user_as_super_admin) }

      it { is_expected.to permit(*base_attributes, :require_two_factor, *super_admin_only_attributes).for(:update, verb: :put, params:).on(:nonprofit) }

      it { is_expected.not_to permit(:verification_status).for(:update, verb: :put, params:).on(:nonprofit) }
    end
  end
end
