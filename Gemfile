source "https://rubygems.org"

ruby "4.0.10"

gem "active_storage_validations", "~> 4.1"
gem "bcrypt", "~> 3.1"
gem "bootsnap", ">= 1.4.4", require: false
gem "image_processing", "~> 2.2"
gem "importmap-rails"
gem "jbuilder", "~> 2.13"
gem "mini_magick", "~> 5.4"
gem "omniauth", "~> 2.3"
gem "omniauth-oauth2", "~> 1.10"
gem "omniauth-rails_csrf_protection", "~> 2.0"
gem "pg", "~> 1.7"
gem "propshaft"
gem "puma", "~> 8.0"
gem "rails", "~> 8.1"
# json 3.x changed JSON.parse arity; ActiveSupport 8.1 session cookie decoding breaks with it
gem "json", "~> 3.1"
gem "stimulus-rails"
gem "turbo-rails"

gem "sentry-rails", "~> 7.0"
gem "sentry-ruby", "~> 7.1"
gem "stackprof"

group :development, :test do
  gem "debug", platforms: [:mri, :windows], require: "debug/prelude"
  gem "factory_bot_rails"
  gem "rspec-rails"
  gem "rubocop", require: false
  gem "rubocop-rails", require: false
  gem "rubocop-rspec", require: false
end

group :development do
  gem "web-console", ">= 4.2.0"
end
