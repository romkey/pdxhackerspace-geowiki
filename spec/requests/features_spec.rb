# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Features export" do
  let(:body) do
    get features_path, headers: { "User-Agent" => "geowiki2rag/0.1" }
    response.parsed_body
  end
  let(:by_name) { body["resources"].index_by { |r| r["name"] } }

  before do
    floor = Map.create!(name: "Main floor", is_default: true)
    Room.create!(map: floor, name: "Laser lab", x1: 10, y1: 10, x2: 40, y2: 40)
    cabinet = Resource.create!(name: "Cabinet left of the laser", description: "Supplies", internal: true)
    cabinet.resource_locations.create!(map: floor, x: 12, y: 30, elevation: 0)
    Resource.create!(name: "Top shelf", parent: cabinet, internal: true)
    rack = Resource.create!(name: "Network rack", admin_only: true, internal: true)
    Resource.create!(name: "Switch", parent: rack, internal: true)
    pallet = Resource.create!(name: "Pallet", internal: true)
    pallet.resource_locations.create!(map: floor, x: 90, y: 90, elevation: 12)
  end

  it "serves maps and rooms without logging in, to a non-browser client" do
    expect(body).to include("format_version" => 1, "maps" => [a_hash_including("name" => "Main floor")])
  end

  it "includes room rectangles" do
    expect(body["rooms"]).to contain_exactly(
      a_hash_including("name" => "Laser lab",
                       "bounds" => { "left" => 10.0, "top" => 10.0, "right" => 40.0, "bottom" => 40.0 })
    )
  end

  it "includes the resource tree" do
    expect(by_name["Top shelf"]["parent_id"]).to eq(by_name["Cabinet left of the laser"]["id"])
  end

  it "places resources in their rooms" do
    expect(by_name["Cabinet left of the laser"]["locations"].first)
      .to include("room_id" => Room.first.id, "position_description" => a_string_starting_with("In Laser lab"))
  end

  it "never includes admin-only resources or anything below them" do
    expect(by_name.keys).to contain_exactly("Cabinet left of the laser", "Top shelf", "Pallet")
  end

  it "describes a point in a zero-width room instead of failing the export" do
    hallway = Room.create!(map: Map.first, name: "Hallway", x1: 60, y1: 0, x2: 60, y2: 40)
    Resource.create!(name: "Coat hook", internal: true).resource_locations.create!(map: Map.first, x: 60, y: 5)

    expect(by_name["Coat hook"]["locations"].first)
      .to include("room_id" => hallway.id, "position_description" => a_string_starting_with("In Hallway"))
  end

  it "handles a point outside every room" do
    expect(by_name["Pallet"]["locations"].first).to include("room_id" => nil, "position_description" => nil)
  end
end
