require "rails_helper"

RSpec.describe ConvertUploadJob, type: :job do
  fixtures :users, :series, :projects, :drafts

  it "converts an upload" do
    upload = create_upload
    described_class.perform_now(upload, "new")
    expect(upload.reload).to be_converted
  end

  it "picks up an upload whose first try was cut off" do
    upload = create_upload
    upload.converting!
    described_class.perform_now(upload, "new")
    expect(upload.reload).to be_converted
  end

  it "does nothing to a finished one" do
    upload = create_upload
    upload.fail_with("unexpected")
    described_class.perform_now(upload, "new")
    expect(upload.reload).to be_failed
  end

  it "tells the writer about an unexpected error, and still fails" do
    upload = create_upload
    allow(Pandoc).to receive(:to_html).and_raise("a bug")
    expect { described_class.perform_now(upload, "new") }.to raise_error("a bug")
    expect(upload.reload).to have_attributes(status: "failed", failure: "unexpected")
  end

  it "creates nothing if the project is deleted while it's converting" do
    upload = create_upload
    allow(Pandoc).to receive(:to_html) do
      Project.find(upload.project_id).destroy!
      "<p>The lamp went out.</p>"
    end
    expect { described_class.perform_now(upload, "new") }.to raise_error(ActiveRecord::RecordNotFound)
    expect([ Upload.count, Draft.count ]).to eq([ 0, 0 ])
  end

  # Solid Queue does the limiting, and it isn't the adapter here, so this only checks what it's told.
  it "shares one slot between every project, held for longer than a conversion can take" do
    jobs = [ create_upload, create_upload(project: projects(:sequel)) ].map { |upload| described_class.new(upload, "new") }
    expect(jobs.map(&:concurrency_key).uniq.size).to eq(1)
    expect(described_class.concurrency_limit).to eq(1)
    expect(described_class.concurrency_duration).to be > Pandoc::TIME_LIMIT
  end
end
