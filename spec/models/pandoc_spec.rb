require "rails_helper"

RSpec.describe Pandoc do
  let(:word_file) { file_fixture("manuscript.docx").binread }

  it "converts a Word file, keeping its formatting" do
    html = described_class.to_html(word_file, from: "docx")
    expect(html).to include("The Lamp</h1>", "<em>never</em>", "<hr />", "In her own handwriting.")
  end

  it "converts Markdown, keeping its formatting" do
    html = described_class.to_html("# Café\n\nIt cost $5, *then* $6.\n\n***\n", from: "commonmark+footnotes")
    expect(html).to include("<h1>Café</h1>", "It cost $5, <em>then</em> $6.", "<hr />")
  end

  it "says when a file can't be read" do
    expect { described_class.to_html("not a Word file", from: "docx") }.to raise_error(Pandoc::Error) { |error|
      expect(error.reason).to eq("unreadable")
    }
  end

  it "stops a conversion that takes too long" do
    stub_const("Pandoc::TIME_LIMIT", 0.2)
    # Stands in for Pandoc getting stuck.
    stub_const("Pandoc::COMMAND", [ "sh", "-c", "exec sleep 30" ])
    allow(Process).to receive(:kill).and_call_original

    expect { described_class.to_html("text", from: "docx") }.to raise_error(Pandoc::Error) { |error|
      expect(error.reason).to eq("too_long")
    }
    expect(Process).to have_received(:kill).with(:KILL, anything)
  end

  it "stops a conversion that uses too much memory" do
    stub_const("Pandoc::COMMAND", Pandoc::COMMAND.map { |part| part.sub("512M", "16M") })
    expect { described_class.to_html("The *lamp* went out.\n\n" * 20_000, from: "commonmark") }.to raise_error(Pandoc::Error) { |error|
      expect(error.reason).to eq("too_big")
    }
  end
end
