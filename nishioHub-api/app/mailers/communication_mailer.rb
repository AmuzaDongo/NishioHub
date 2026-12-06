class CommunicationMailer < ApplicationMailer
  def preview
    category,@heading,@body,path=EmailCatalog.fetch(params[:preview])
    @url=frontend_url(path);@button='Open NishioHub';@reference='PREVIEW';@delivery=nil;@inquiry=nil
    mail(to:MailIdentity::INFO,from:MailIdentity.from(category),reply_to:MailIdentity.reply_to(category),subject:@heading) do |format|
      format.html {render 'transactional'}
      format.text {render 'transactional'}
    end
  end
  def transactional
    @delivery=EmailDelivery.find(params[:delivery_id]);definition=EmailCatalog.fetch(@delivery.event)
    @heading=@delivery.subject;@body=definition[2];@button='Open NishioHub';@url=frontend_url(definition[3]);@reference=nil;@details=[];@inquiry=nil;@reply_body=nil
    if @delivery.event.in?(%w[verification password_reset])
      user=@delivery.user
      @url=frontend_url("#{definition[3]}?token=#{CGI.escape(EmailToken.encode(user.email,purpose:@delivery.event,auth_version:user.auth_version))}")
    end
    if @delivery.source_type=='Billing::Order'
      order=Billing::Order.find(@delivery.source_id)
      raise 'Invalid financial notification recipient' unless order.payer_id==@delivery.user_id
      @reference=order.reference;@url=frontend_url("/checkout/#{order.id}")
    end
    if @delivery.source_type=='Notification'
      notification=Notification.find_by(id:@delivery.source_id,user_id:@delivery.user_id)
      @url=frontend_url(notification.href) if notification
    end
    if @delivery.source_type=='PublicInquiry'
      inquiry=PublicInquiry.find_by(id:@delivery.source_id)
      @reference=inquiry&.reference
      if @delivery.event=='inquiry_staff'
        @url=frontend_url("/admin/inquiries?inquiry=#{inquiry&.id}")
        if inquiry && !inquiry.restricted_contact? && @delivery.recipient_email.in?([MailIdentity::INFO,MailIdentity::SUPPORT])
          @inquiry=inquiry
          @body='A new contact message has been received. You can reply to the sender directly or review the saved inquiry on NishioHub.'
        end
      end
    end
    if @delivery.event=='inquiry_reply' && @delivery.source_type=='InquiryEntry'
      entry=InquiryEntry.includes(:public_inquiry).find(@delivery.source_id)
      raise 'Reply is not eligible for email' unless entry.email_permitted? && @delivery.recipient_email==entry.public_inquiry.email
      @reply_body=entry.body;@reference=entry.public_inquiry.reference
      @body='Our team has replied to your inquiry. You can reply to this email if you need further assistance.'
    end
    if @delivery.source_type=='EventRegistration' 
      registration=EventRegistration.includes(:event).find_by(id:@delivery.source_id)
      if registration
        event=registration.event
        @url=frontend_url("/community-events/#{registration.event_id}")
        @details=[['Event',event.title],['Starts',event.starts_at.in_time_zone(SystemSetting.config['timezone']).strftime('%b %d, %Y · %H:%M %Z')],['Location / format',event.location.presence || event.format],['Registration',registration.status.humanize],['Event status',event.status.humanize]]
      end
    end
    headers['X-MT-Category']=@delivery.category
    headers['X-MT-Custom-Variables']={delivery_id:@delivery.id.to_s,delivery_reference:@delivery.correlation_reference}.to_json
    headers['X-NishioHub-Delivery-ID']=@delivery.id.to_s
    headers['Message-ID']="nishiohub-#{@delivery.id}-#{@delivery.created_at.to_i}@nishiohub.com"
    mail(to:@delivery.recipient_email,from:"#{@delivery.sender_name} <#{@delivery.sender_email}>",reply_to:reply_address,subject:@heading) do |format|
      format.html
      format.text
    end
  end
  private
  def reply_address
    if @delivery.event=='inquiry_staff'
      inquiry=PublicInquiry.find_by(id:@delivery.source_id)
      return inquiry.email if inquiry&&!inquiry.restricted_contact?&&inquiry.email.match?(URI::MailTo::EMAIL_REGEXP)&&!inquiry.email.match?(/[\r\n]/)
    end
    return MailIdentity::INFO if @delivery.event=='inquiry_received' && @delivery.category=='general'
    MailIdentity.reply_to(@delivery.category)
  end
end
