require "rails_helper"

RSpec.describe DeleteAccountJob, type: :job do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  it "deletes a writer's account and their work" do
    described_class.perform_now(users(:one))
    expect(User.exists?(users(:one).id)).to be(false)
    expect([ Project.count, Chapter.count ]).to eq([ 0, 0 ])
  end

  it "keeps a reader's comments, under their pseudonym" do
    reader = readerships(:reader)
    comment = chapters(:opening).comments.create!(readership: reader, body: "Lovely.", start_offset: 0, end_offset: 3)
    described_class.perform_now(reader.user)
    expect(comment.reload.readership).to have_attributes(user: nil, pseudonym: reader.pseudonym)
  end
end
