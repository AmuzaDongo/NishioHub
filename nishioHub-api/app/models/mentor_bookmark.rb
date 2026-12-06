class MentorBookmark < ApplicationRecord
  belongs_to :user
  belongs_to :mentor, class_name: 'User'
  validates :mentor_id, uniqueness: {scope: :user_id}
end
