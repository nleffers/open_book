# A comment's votes, for the writer and for support: how many each way, and who. Nothing while there are none.
class Comments::VotesComponent < ApplicationComponent
  include ViewComponent::Serializable

  def initialize(comment:, for_support: false)
    @comment = comment
    @for_support = for_support
  end

  private
    attr_reader :comment, :for_support

    def votes_by_side
      agreed, disagreed = comment.votes.sort_by(&:created_at).partition(&:agree)
      { "agree" => agreed, "disagree" => disagreed }.select { |_, votes| votes.any? }
    end

    # To the writer, a reader from Open Mic is only their pseudonym. Support sees everyone's email address.
    def voter_names(votes)
      votes.map { |vote|
        reader = vote.readership
        email_address = reader.user&.email_address if for_support || !reader.open_mic
        email_address ||= "a deleted account" if for_support
        email_address ? "#{reader.pseudonym} (#{email_address})" : reader.pseudonym
      }.join(", ")
    end
end
