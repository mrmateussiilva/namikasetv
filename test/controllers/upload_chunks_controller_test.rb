require "test_helper"

class UploadChunksControllerTest < ActionDispatch::IntegrationTest
  test "should get create" do
    get upload_chunks_create_url
    assert_response :success
  end

  test "should get show" do
    get upload_chunks_show_url
    assert_response :success
  end

  test "should get progress" do
    get upload_chunks_progress_url
    assert_response :success
  end

  test "should get complete" do
    get upload_chunks_complete_url
    assert_response :success
  end
end
