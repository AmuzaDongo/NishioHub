class Api::V1::Billing::DocumentsController < ApplicationController
  before_action :authenticate_user!
  before_action { response.headers['Cache-Control'] = 'private, no-store' }

  def show
    document = authorized_document
    render json: Payments::DocumentDetails.call(document, actor: current_user)
  end

  def download
    document = authorized_document
    Payments::Policy.audit(current_user, 'document.downloaded', document)
    send_data Payments::DocumentPdf.render(document), type: 'application/pdf', filename: "#{document.reference}.pdf", disposition: 'attachment'
  end

  private

  def authorized_document
    Payments::Policy.read_scope(current_user).find(params[:order_id]).documents.find(params[:id])
  end
end
