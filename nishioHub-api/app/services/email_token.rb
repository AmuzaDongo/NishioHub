module EmailToken
  ALGORITHM = "HS256"

  def self.secret
    ENV.fetch("EMAIL_TOKEN_SECRET") { Rails.application.key_generator.generate_key("email-tokens", 32) }
  end

  def self.encode(email, exp: 30.minutes.from_now, purpose: 'verification', auth_version: nil)
    JWT.encode({ sub: email, exp: exp.to_i, purpose: purpose, auth_version: auth_version }, secret, ALGORITHM)
  end

  def self.decode(token, purpose: 'verification')
    payload=JWT.decode(token, secret, true, algorithm: ALGORITHM).first
    return nil unless (payload['purpose']||'verification')==purpose
    user=User.find_by(email:payload['sub'])
    return nil if payload['auth_version'] && user&.auth_version!=payload['auth_version']
    payload['sub']
  rescue JWT::DecodeError
    nil
  end
end
