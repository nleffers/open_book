# Whether the app can reach its database, for the uptime monitor (#85). Rails' own /up page only says that the app is running.
# If the query fails, so does the page.
class DatabaseChecksController < ActionController::Base
  def show
    ActiveRecord::Base.with_connection { |connection| connection.select_value("SELECT 1") }
    head :ok
  end
end
