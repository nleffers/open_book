# The names readers go by, such as "Quiet Heron". They're picked at random, so a pseudonym says nothing
# about who the reader is, or about their pseudonyms in other projects.
module Pseudonym
  ADJECTIVES = %w[
    Agile Amber Ample Autumn Bold Brave Breezy Bright Brisk Calm Candid Careful Cheerful Civil Clear Clever Coastal
    Copper Cosmic Cozy Curious Daring Dapper Distant Eager Early Earnest Easy Electric Evening Fabled Faithful Fleet
    Floral Fond Friendly Gentle Gilded Glad Golden Graceful Happy Hidden Honest Humble Jolly Keen Kind Lively Lucky
    Lunar Mellow Merry Mighty Misty Modest Morning Nimble Noble Northern Patient Peaceful Placid Plucky Polite Quick
    Quiet Rapid Restful Silver Sincere Solar Spirited Steady Sunny Swift Tidy Tranquil Upbeat Velvet Vivid Warm
    Wandering Winter Witty
  ].freeze

  NOUNS = %w[
    Acorn Alder Aspen Badger Beacon Beaver Birch Bison Bluebird Brook Canyon Cedar Comet Condor Coral Cormorant Crane
    Cricket Curlew Cypress Dolphin Dragonfly Egret Elm Falcon Fern Finch Firefly Fjord Fox Gannet Gazelle Glacier
    Harbor Hare Harrier Hawk Hazel Hedgehog Heron Ibis Island Juniper Kestrel Kingfisher Lantern Lark Lighthouse Lynx
    Magpie Maple Marten Meadow Merlin Moth Nightingale Oak Orchard Oriole Osprey Otter Owl Pebble Pelican Petrel Pine
    Plover Puffin Quail Raven Reef River Robin Sandpiper Seal Sparrow Spruce Starling Swallow Tern Thistle Thrush
    Willow Wren
  ].freeze

  ALL = ADJECTIVES.product(NOUNS).map { |pair| pair.join(" ") }.freeze

  def self.pick(except: [])
    (ALL - except).sample(random: SecureRandom)
  end
end
