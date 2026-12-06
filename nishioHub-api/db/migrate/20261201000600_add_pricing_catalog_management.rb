class AddPricingCatalogManagement < ActiveRecord::Migration[8.1]
  def change
    [:billing_plans,:billing_offerings].each do |table|
      add_column table,:archived_at,:datetime
      add_column table,:lock_version,:integer,null:false,default:0
    end
  end
end
