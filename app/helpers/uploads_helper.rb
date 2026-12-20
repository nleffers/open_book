module UploadsHelper
  def way_label(way)
    case way
    when "whole" then "Don't split it"
    when "lines" then "Lines like “Chapter 1”"
    else "Heading #{way.delete_prefix("h")}"
    end
  end

  def word_count(number)
    "#{number_with_delimiter(number)} #{"word".pluralize(number)}"
  end
end
