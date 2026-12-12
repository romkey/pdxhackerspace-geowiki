# frozen_string_literal: true

# Read-only JSON export of every map feature a visitor can see without
# logging in: maps (floors and layers), rooms with their rectangles, and
# every resource that is not admin-only, with its map positions. Consumed by
# geowiki2rag to build the location registry.
#
# No login: admin-only resources, and anything below one, are never
# included, so an anonymous fetch sees exactly what an anonymous browser can.
class FeaturesController < ApplicationController
  FORMAT_VERSION = 1

  skip_before_action :authenticate_user!

  def index
    maps = Map.includes(:rooms, image_attachment: :blob).order(:id).to_a
    resources = visible_resources
    visible_ids = resources.to_set(&:id)

    render json: {
      format_version: FORMAT_VERSION,
      generated_at: Time.current.iso8601,
      site: site_hash,
      maps: maps.map { |m| map_hash(m) },
      rooms: maps.flat_map { |m| m.rooms.sort_by(&:id).map { |r| room_hash(r) } },
      resources: resources.map { |r| resource_hash(r, visible_ids) },
    }
  end

  private

  def visible_resources
    all = Resource.includes(:resource_urls, :resource_external_locations, resource_locations: { map: :rooms })
      .order(:id).to_a
    by_id = all.index_by(&:id)
    all.reject { |r| hidden?(r, by_id) }
  end

  # Admin-only, or below an admin-only ancestor.
  def hidden?(resource, by_id, seen = Set.new)
    return true if resource.admin_only?
    return false if resource.parent_id.nil? || seen.include?(resource.id)

    parent = by_id[resource.parent_id]
    parent.nil? || hidden?(parent, by_id, seen << resource.id)
  end

  def site_hash
    config = SiteConfig.first
    return {} unless config

    {
      organization_name: config.organization_name,
      address: config.address,
      latitude: config.latitude&.to_f,
      longitude: config.longitude&.to_f,
    }
  end

  def map_hash(map)
    {
      id: map.id,
      name: map.name,
      parent_id: map.parent_id,
      is_default: map.is_default?,
      scale: scale_hash(map),
      image_url: map.image.attached? ? url_for(map.image) : nil,
      url: map_url(map),
      updated_at: map.updated_at.iso8601,
    }
  end

  def scale_hash(map)
    return nil unless map.has_scale?

    { pixels: map.scale_pixels.to_f, real_value: map.scale_real_value.to_f, unit: map.scale_unit }
  end

  def room_hash(room)
    {
      id: room.id,
      map_id: room.map_id,
      name: room.name,
      # Percent of the map image, 0-100; y grows downward (south).
      bounds: { left: room.left.to_f, top: room.top.to_f, right: room.right.to_f, bottom: room.bottom.to_f },
      height_inches: room.height&.to_f,
      url: map_url(room.map_id),
      updated_at: room.updated_at.iso8601,
    }
  end

  def resource_hash(resource, visible_ids)
    {
      id: resource.id,
      name: resource.name,
      description: resource.description,
      icon: resource.icon,
      internal: resource.internal?,
      parent_id: visible_ids.include?(resource.parent_id) ? resource.parent_id : nil,
      urls: resource.resource_urls.map { |u| { label: u.label, url: u.url } },
      locations: resource.resource_locations.map { |loc| location_hash(loc) },
      external_locations: resource.resource_external_locations.map { |loc| external_hash(loc) },
      url: resource_url(resource),
      created_at: resource.created_at.iso8601,
      updated_at: resource.updated_at.iso8601,
    }
  end

  def location_hash(location)
    room = location.room
    {
      map_id: location.map_id,
      room_id: room&.id,
      x: location.x.to_f,
      y: location.y.to_f,
      elevation_inches: location.elevation&.to_f,
      # ResourceLocation#position_description assumes the point is in a room.
      position_description: room ? location.position_description(include_distance: true) : nil,
      updated_at: location.updated_at.iso8601,
    }
  end

  def external_hash(location)
    {
      label: location.label,
      address: location.address,
      latitude: location.latitude.to_f,
      longitude: location.longitude.to_f,
      url: location.url,
    }
  end
end
