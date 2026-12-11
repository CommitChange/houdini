# frozen_string_literal: true

module Maintenance
  # Sets a recurring donation's supporter_id to its donation's supporter where the two differ
  class AlignRecurringDonationSupportersTask < MaintenanceTasks::Task
    def collection
      RecurringDonation.joins(:donation)
        .where("recurring_donations.supporter_id IS DISTINCT FROM donations.supporter_id")
    end

    def process(recurring_donation)
      recurring_donation.update_column(:supporter_id, recurring_donation.donation.supporter_id)
    end

    def count
      collection.count
    end
  end
end
