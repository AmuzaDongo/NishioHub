class EmailRequestLimit < ApplicationRecord
  def self.allow?(key,limit:5)
    digest=OpenSSL::HMAC.hexdigest('SHA256',Rails.application.secret_key_base,key)
    transaction do
      connection.execute("SELECT pg_advisory_xact_lock(#{digest.first(15).to_i(16)})")
      return false if where(digest:digest,created_at:1.hour.ago..).count>=limit
      create!(digest:digest,created_at:Time.current);true
    end
  end
end
