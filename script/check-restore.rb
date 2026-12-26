# Run by script/restore-backup.sh, on the database it restored. A chapter that can't be decrypted raises an error.
Chapter.find_each { |chapter| [ chapter.title, chapter.body_html ] }

[ User, Project, Draft, Chapter, Comment ].each { |model| puts "#{model.count.to_s.rjust(6)} #{model.model_name.human.downcase.pluralize}" }
puts "Newest account: #{User.maximum(:created_at) || "none"}"
puts "Newest chapter: #{Chapter.maximum(:created_at) || "none"}"
