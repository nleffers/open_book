# One version of a project's manuscript. Drafts number themselves within their project: 1, 2, 3. A
# number is never reused, even after its draft is deleted, so the project remembers the last one.
class Draft < ApplicationRecord
  belongs_to :project
  has_many :chapters, -> { order(:position) }, dependent: :destroy

  before_create :take_the_next_number

  private
    # Locks the project's row, so two uploads at once can't get the same number.
    def take_the_next_number
      self.number = Project.lock.find(project_id).increment!(:last_draft_number).last_draft_number
    end
end
