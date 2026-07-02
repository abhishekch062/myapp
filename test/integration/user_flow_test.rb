require "test_helper"

class UserFlowTest < ActionDispatch::IntegrationTest
  test "user can sign up and reach profile" do
    assert_difference("User.count", 1) do
      post sign_up_path, params: {
        user: {
          full_name: "New User",
          email: "new@example.com",
          phone: "9999999999",
          address: "42 New Street",
          city: "Pune",
          state: "Maharashtra",
          country: "India",
          postal_code: "411001",
          bio: "Testing signup flow",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end

    assert_redirected_to profile_path
    follow_redirect!
    assert_response :success
    assert_match "New User", response.body
  end

  test "logged in user can upload a document" do
    post login_path, params: { email: users(:one).email, password: "password123" }
    assert_redirected_to profile_path

    assert_difference("ActiveStorage::Attachment.count", 1) do
      post documents_path, params: {
        documents: [fixture_file_upload("sample.txt", "text/plain")]
      }
    end

    assert_redirected_to profile_path
    follow_redirect!
    assert_match "sample.txt", response.body
  end
end
