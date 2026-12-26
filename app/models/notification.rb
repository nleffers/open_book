# Tells a reader, in the bell in the header, that a draft is up or that more of its chapters can be read.
# Readership#notify makes them, and sends the email that says the same.
class Notification < ApplicationRecord
  belongs_to :readership
  belongs_to :draft

  scope :unread, -> { where(read_at: nil) }

  after_create_commit { readership.user.update_bell }

  def message
    if new_draft?
      "Draft #{draft.number} of #{draft.project.title} is up"
    else
      "New #{draft.unit.pluralize} in #{draft.project.title}, draft #{draft.number}"
    end
  end

  def read!
    update!(read_at: Time.current) unless read_at
  end
end
