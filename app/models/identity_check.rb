# A moderator finding out who made a reported comment. Nothing deletes these, so they're the log of every time.
class IdentityCheck < ApplicationRecord
  belongs_to :reported_comment
  belongs_to :moderator, class_name: "User", optional: true
end
