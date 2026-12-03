class Area < ApplicationRecord
  has_many :users, dependent: :restrict_with_error
  has_many :cats, dependent: :restrict_with_error
  has_many :sightings, dependent: :restrict_with_error
  validates :name, presence: true
end
