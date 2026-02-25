require "test_helper"

class MemoryTest < ActiveSupport::TestCase
  test "validates content presence" do
    memory = Memory.new(agent: agents(:default), content: nil)
    assert_not memory.valid?
    assert_includes memory.errors[:content], "can't be blank"
  end

  test "recent scope orders by last_accessed_at desc" do
    mems = Memory.recent.to_a
    mems.each_cons(2) do |a, b|
      assert a.last_accessed_at >= b.last_accessed_at if a.last_accessed_at && b.last_accessed_at
    end
  end

  test "by_category scope filters correctly" do
    mems = Memory.by_category("user_preference")
    mems.each { |m| assert_equal "user_preference", m.category }
  end

  test "search scope finds by content" do
    results = Memory.search("Armen")
    assert results.any?
    assert results.any? { |m| m.content.include?("Armen") }
  end

  test "search scope finds by key" do
    results = Memory.search("user_name")
    assert results.any?
    assert results.any? { |m| m.key == "user_name" }
  end
end
