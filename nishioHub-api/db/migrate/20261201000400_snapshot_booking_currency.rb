class SnapshotBookingCurrency < ActiveRecord::Migration[8.1]
  def change
    add_column :bookings,:billing_currency,:string,limit:3
  end
end
