class DocumentsController < ApplicationController
  before_action :require_login

  def create
    if params[:documents].present?
      current_user.documents.attach(params[:documents])
      redirect_to profile_path, notice: "Documents uploaded successfully."
    else
      redirect_to profile_path, alert: "Please choose at least one document."
    end
  end

  def destroy
    attachment = current_user.documents.attachments.find(params[:id])
    attachment.purge
    redirect_to profile_path, notice: "Document removed."
  end
end
