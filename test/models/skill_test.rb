require "test_helper"

class SkillTest < ActiveSupport::TestCase
  test "validates name presence" do
    skill = Skill.new(slug: "test")
    assert_not skill.valid?
    assert_includes skill.errors[:name], "can't be blank"
  end

  test "validates slug uniqueness" do
    existing = skills(:web_research)
    skill = Skill.new(name: "Dupe", slug: existing.slug)
    assert_not skill.valid?
    assert_includes skill.errors[:slug], "has already been taken"
  end

  test "auto-generates slug from name" do
    skill = Skill.new(name: "My Cool Skill", instructions: "Do cool things", source: "database")
    skill.valid?
    assert_equal "my-cool-skill", skill.slug
  end

  test "triggers returns array from metadata" do
    skill = skills(:web_research)
    assert_includes skill.triggers, "research"
    assert_includes skill.triggers, "search"
  end

  test "triggers returns empty array when no metadata" do
    skill = Skill.new
    assert_equal [], skill.triggers
  end

  test "always_on? when no triggers" do
    skill = skills(:always_on)
    assert skill.always_on?
  end

  test "not always_on? when triggers exist" do
    skill = skills(:web_research)
    assert_not skill.always_on?
  end

  test "enabled scope filters correctly" do
    enabled = Skill.enabled
    enabled.each { |s| assert s.enabled? }
    assert_not enabled.include?(skills(:disabled_skill))
  end

  test "for_agent includes global and agent skills" do
    agent = agents(:default)
    agent_skills = Skill.for_agent(agent)
    assert agent_skills.include?(skills(:web_research)) # agent-owned
    assert agent_skills.include?(skills(:always_on)) # global (nil agent)
  end
end
