# One ban and its appeal, for whoever made it. The refusal question is asked before turning an appeal down.
class Bans::DetailsComponent < ApplicationComponent
  def initialize(ban:, lift_url:, refusal_url:, refusal_question: nil)
    @ban = ban
    @lift_url = lift_url
    @refusal_url = refusal_url
    @refusal_question = refusal_question
  end

  private
    attr_reader :ban, :lift_url, :refusal_url, :refusal_question
end
