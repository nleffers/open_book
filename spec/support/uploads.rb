# Creates uploads the way a writer's file would, and clears the files they leave in tmp/storage.
module UploadHelpers
  def create_upload(content = "The lamp went out.", file_type: "text", project: projects(:novel))
    project.uploads.create!(file_type:, file: { io: StringIO.new(content), filename: "The Lighthouse FINAL.txt" })
  end
end

RSpec.configure do |config|
  config.include UploadHelpers

  config.after(:suite) do
    FileUtils.rm_rf(Dir.glob("#{ActiveStorage::Blob.service.root}/*"))
  end
end
