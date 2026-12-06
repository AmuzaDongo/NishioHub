Rails.application.config.filter_parameters += %i[
  inquiry credentials passw secret token _key crypt salt certificate otp ssn
]

Rails.application.config.filter_parameters += [:email, :recipient_email, :message, :body, :review_note, :contact_email, :signature, :Mailtrap_Signature]

Rails.application.config.filter_parameters += [:phone_number]

Rails.application.config.filter_parameters += [:consumer_key,:consumer_secret,:confirmation_code,:encrypted_details,:checkout_url,:billing_address,:evidence_reference]

Rails.application.config.filter_parameters += [:details,:payment_account]
