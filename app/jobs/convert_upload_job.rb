# Turns one upload into chapters. Only one runs at a time, because Pandoc can use more memory than the rest
# of the app. If a job is cut off without saying so, the next one starts once the duration is up.
class ConvertUploadJob < ApplicationJob
  limits_concurrency to: 1, key: "pandoc", duration: 5.minutes

  def perform(upload, destination, version_ids = nil)
    upload.convert(destination, version_ids) if upload.unfinished?
  rescue
    # Tell the writer, and still let the job fail, so the error isn't hidden.
    upload.fail_with("unexpected") if upload.reload.unfinished?
    raise
  end
end
