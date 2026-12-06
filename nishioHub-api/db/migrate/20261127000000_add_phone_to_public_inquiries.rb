class AddPhoneToPublicInquiries < ActiveRecord::Migration[8.1]
  def change
    add_column :public_inquiries,:phone_number,:string,limit:32,null:false,default:''
  end
end
