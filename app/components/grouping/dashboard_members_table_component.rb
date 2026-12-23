# frozen_string_literal: true

class Grouping::DashboardMembersTableComponent < ViewComponent::Base
  def initialize(presenter:, market_application:)
    @presenter = presenter
    @market_application = market_application
  end

  private

  attr_reader :presenter, :market_application

  def members
    presenter.members
  end

  def badge_parts(label)
    words = label.split
    return [label] if words.size < 3

    [words[0..-2].join(' '), words.last]
  end

  def wrapping_badge_class(label)
    'grouping-dashboard-members-table__wrapping-badge' if badge_parts(label).size > 1
  end

  def badge_content(label)
    parts = badge_parts(label)
    return label if parts.one?

    safe_join(parts.map { |part| tag.span(part, class: 'grouping-dashboard-members-table__unbreakable') }, ' ')
  end
end
