# License: AGPL-3.0-or-later WITH Web-Template-Output-Additional-Permission-3.0-or-later
FactoryBot.define do
  factory :refund, aliases: [:refund_base] do
    trait :from_donation do
      amount { 100 }
      reason { "duplicate" }
      charge { build(:charge_base, payment: build(:payment, donation: build(:donation))) }
      payment {
        build(:payment,
          kind: "Refund",
          gross_amount: -amount,
          date: Time.current,
          supporter: charge.supporter,
          nonprofit: charge.nonprofit)
      }
    end

    trait :not_from_donation do
      amount { 100 }
      reason { "duplicate" }
      charge { build(:charge_base, payment: build(:payment)) }
      payment {
        build(:payment,
          kind: "Refund",
          gross_amount: -amount,
          date: Time.current,
          supporter: charge.supporter,
          nonprofit: charge.nonprofit)
      }
    end
  end
end
