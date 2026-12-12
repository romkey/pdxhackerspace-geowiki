# frozen_string_literal: true

require "rails_helper"

RSpec.describe Room do
  let(:map) { Map.create!(name: "Floor", scale_pixels: 10, scale_real_value: 5) }

  it "describes a point by where it falls in the room" do
    room = described_class.create!(map: map, name: "Lab", x1: 0, y1: 0, x2: 30, y2: 30)

    expect(room.position_description_for(2, 2)).to start_with("In Lab, near the northwest corner")
  end

  it "describes a point in a zero-width room without dividing by zero" do
    room = described_class.create!(map: map, name: "Hallway", x1: 10, y1: 0, x2: 10, y2: 30)

    expect(room.position_description_for(10, 2)).to eq("In Hallway, near the north wall (1.0 feet from north wall)")
  end

  it "describes a point in a zero-size room as centred" do
    room = described_class.create!(map: map, name: "Pin", x1: 10, y1: 10, x2: 10, y2: 10)

    expect(room.position_description_for(10, 10)).to eq("In Pin, in the center")
  end
end
