# frozen_string_literal: true

require "rails_helper"

RSpec.describe OmniAuth::Strategies::Authentik do
  let(:strategy) { described_class.new(->(_) { [200, {}, []] }, "client-id", "client-secret") }

  around do |example|
    previous_host = OmniAuth.config.full_host
    example.run
  ensure
    OmniAuth.config.full_host = previous_host
  end

  def stub_profile(profile)
    allow(strategy).to receive(:raw_info).and_return(profile)
  end

  it "uses the subject as the uid" do
    stub_profile("sub" => "abc", "email" => "a@example.com", "name" => "A", "preferred_username" => "a")

    expect(strategy.uid).to eq("abc")
    expect(strategy.info[:email]).to eq("a@example.com")
    expect(strategy.info[:name]).to eq("A")
    expect(strategy.info[:nickname]).to eq("a")
  end

  it "falls back to the email when the subject or name is missing" do
    stub_profile("email" => "a@example.com")

    expect(strategy.uid).to eq("a@example.com")
    expect(strategy.info[:name]).to eq("a@example.com")
    expect(strategy.info[:nickname]).to eq("a@example.com")
  end

  it "builds the callback URL from the configured public host" do
    OmniAuth.config.full_host = "https://geowiki.example.com"

    expect(strategy.callback_url).to eq("https://geowiki.example.com/auth/authentik/callback")
  end

  it "loads userinfo from the Authentik userinfo URL" do
    strategy.options.client_options[:site] = "https://authentik.example.com"
    strategy.options.client_options[:userinfo_url] = "/application/o/userinfo/"
    payload = { "sub" => "abc", "email" => "a@example.com", "groups" => ["geowiki-users"] }
    response = instance_double(OAuth2::Response, parsed: payload)
    token = instance_double(OAuth2::AccessToken)
    userinfo = "https://authentik.example.com/application/o/userinfo/"
    allow(strategy).to receive(:access_token).and_return(token)
    allow(token).to receive(:get).with(userinfo).and_return(response)

    expect(strategy.raw_info).to eq(payload)
    expect(strategy.extra[:raw_info]).to eq(payload)
  end
end
