class ApplicationMailer < ActionMailer::Base
  self.delivery_job = EmailDeliveryJob

  default from: "Open Book <no-reply@open-book-mail.nleffers.dev>"
  layout "mailer"
end
