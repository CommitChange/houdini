class AddReceiptQueuedAtToStripePaymentIntents < ActiveRecord::Migration[7.1]
  def change
    add_column :stripe_payment_intents, :receipt_queued_at, :datetime, comment: "When Slipflow queued the donor's receipt for this payment; null until then. Slipflow sends a receipt only while it's null, so each payment gets one"
  end
end
