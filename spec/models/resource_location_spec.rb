# frozen_string_literal: true

require "rails_helper"

RSpec.describe ResourceLocation do
  let(:map) { Map.create!(name: "Floor") }
  let(:resource) { Resource.create!(name: "Pallet", internal: true) }

  it "has no description, rather than raising, for a raised point outside every room" do
    location = described_class.create!(resource: resource, map: map, x: 50, y: 50, elevation: 12)

    expect(location.position_description).to be_nil
  end
end
