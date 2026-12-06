class Api::V1::EmailPreferencesController < ApplicationController
  before_action :authenticate_user!
  before_action { response.headers['Cache-Control']='private, no-store' }
  def show
    preference=current_user.email_preference || current_user.build_email_preference(topics:{})
    render json:{topics:preference.effective,optional_eligible:eligible?,marketing_enabled:false,essential_enabled:true,notice:'Account and requested transaction emails remain enabled. Marketing is disabled. Optional learner emails require a verified guardian workflow, which is not yet available.'}
  end
  def update
    source=params.require(:topics)
    raise Administration::Rejected.new('Preferences must be an object',:unprocessable_entity) unless source.is_a?(ActionController::Parameters)
    data=source.to_unsafe_h
    unless (data.keys-EmailPreference::TOPICS).empty? && data.values.all?{|v|[true,false].include?(v)}
      return render_error('Invalid email preferences',:unprocessable_entity)
    end
    return render_error('Optional email is not eligible for this account',:forbidden) if !eligible? && data.values.include?(true)
    preference=current_user.email_preference || current_user.build_email_preference
    preference.update!(topics:preference.topics.merge(data),consented_at:Time.current)
    show
  end
  private
  def eligible?
    application=current_user.mentor_application
    current_user.is_verified? && (current_user.platform_admin? || (application&.status=='approved' && application.date_of_birth && application.date_of_birth<=18.years.ago.to_date))
  end
end
