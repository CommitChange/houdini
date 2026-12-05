# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
FactoryBot.define do
  factory :refund, aliases: [:refund_base] do
    amount { 100 }
    reason { "duplicate" }

    trait :with_payment do
      payment {
        build(:payment,
          kind: "Refund",
          gross_amount: -amount,
          date: Time.current,
          supporter: charge.supporter,
          nonprofit: charge.nonprofit)
      }

      charge { build(:charge_base, payment: build(:payment, donation: build(:donation))) }
    end

    trait :from_donation do
      with_payment
    end

    trait :not_from_donation do
      charge { build(:charge_base, payment: build(:payment)) }
    end
  end
end
