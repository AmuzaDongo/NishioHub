class Api::V1::MentorMenteesController < ApplicationController
  before_action :require_mentor!
  before_action { response.headers['Cache-Control'] = 'no-store' }

  def index
    render json: query.index(params)
  end

  def show
    render json: query.detail(query.find!(params[:id]))
  end

  def records
    render json: query.records(query.find!(params[:id]), params[:kind], params)
  end

  private

  def query = @query ||= MentorMenteeQuery.new(current_user)
end
