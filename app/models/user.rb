require "digest"
require "securerandom"

class User < ApplicationRecord
  has_many_attached :documents

  attr_accessor :password, :password_confirmation

  before_validation :normalize_email
  before_save :encrypt_password, if: :password_present?

  validates :full_name, presence: true
  validates :email, presence: true, uniqueness: { case_sensitive: false }
  validates :password, presence: true, confirmation: true, length: { minimum: 6 }, if: :password_required?
  validates :password_confirmation, presence: true, if: :password_required?

  def self.authenticate(email, password)
    user = find_by(email: email.to_s.downcase.strip)
    return unless user
    return user if user.password_hash == self.hash_password(password, user.password_salt)
  end

  def profile_complete?
    full_name.present? && phone.present? && address.present?
  end

  private

  def self.hash_password(password, salt)
    Digest::SHA256.hexdigest("#{salt}--#{password}")
  end

  def encrypt_password
    self.password_salt = password_salt.presence || SecureRandom.hex(16)
    self.password_hash = self.class.hash_password(password, password_salt)
  end

  def normalize_email
    self.email = email.to_s.downcase.strip
  end

  def password_present?
    password.present?
  end

  def password_required?
    new_record? || password_present?
  end
end
