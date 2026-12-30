class AddUseSlipflowToNonprofits < ActiveRecord::Migration[7.1]
  def change
    add_column :nonprofits, :use_slipflow, :boolean, default: false, null: false
  end
end
