module DashboardBddActivityKind
  def self.set(post, kind)
    # The scaffold stores post bodies but has no persisted activity type yet.
    (Thread.current[:dashboard_bdd_activity_kinds] ||= {})[post.id] = kind
  end

  def activity_kind
    kind = Thread.current[:dashboard_bdd_activity_kinds]&.[](id)
    return kind if kind

    super if defined?(super)
  end
end

EventPost.prepend(DashboardBddActivityKind)

After("@activity_stream") do
  Thread.current[:dashboard_bdd_activity_kinds] = nil
end
