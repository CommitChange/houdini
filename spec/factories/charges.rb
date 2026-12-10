# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
FactoryBot.define do
  factory :charge do
    stripe_charge_id { "ch_test_id" }
  end

  factory :charge_base, class: "Charge" do
    stripe_charge_id { "ch_test_id" }
    amount { 10000 }
    nonprofit { supporter.nonprofit }
    supporter { association :supporter_base }

    trait :with_payment do
      payment { association :payment_base, supporter: supporter, nonprofit: nonprofit, gross_amount: amount, date: Time.current }
    end

    trait :with_nonexistent_nonprofit do
      after(:create) do |charge|
        charge.update_columns(nonprofit_id: Nonprofit.maximum(:id).to_i + 1)
      end
    end
  end
end
