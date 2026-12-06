class AddPlanPresentation < ActiveRecord::Migration[8.1]
  def change
    add_column :billing_plans,:presentation,:jsonb,null:false,default:{}
  end
end
