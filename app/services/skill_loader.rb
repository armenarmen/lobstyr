class SkillLoader
  def initialize(agent)
    @agent = agent
  end

  def load
    db_skills + filesystem_skills
  end

  private

  def db_skills
    Skill.enabled.for_agent(@agent).filter_map do |skill|
      next unless skill.always_on? || trigger_matched?(skill)

      {
        name: skill.name,
        instructions: skill.instructions,
        source: "database"
      }
    end
  end

  def filesystem_skills
    skills_dir = Rails.root.join("lobstyr/skills")
    return [] unless skills_dir.exist?

    Dir.glob(skills_dir.join("*/SKILL.md")).filter_map do |path|
      parse_skill_file(path)
    end
  end

  def parse_skill_file(path)
    content = File.read(path)

    # Parse YAML frontmatter
    if content.match?(/\A---\s*\n/)
      parts = content.split(/^---\s*$/, 3)
      if parts.length >= 3
        frontmatter = YAML.safe_load(parts[1]) || {}
        body = parts[2].strip

        return nil if frontmatter["enabled"] == false

        return {
          name: frontmatter["name"] || File.basename(File.dirname(path)).titleize,
          instructions: body,
          source: "filesystem"
        }
      end
    end

    # No frontmatter — use directory name and full content
    {
      name: File.basename(File.dirname(path)).titleize,
      instructions: content,
      source: "filesystem"
    }
  end

  def trigger_matched?(_skill)
    # Future: match triggers against conversation context
    false
  end
end
