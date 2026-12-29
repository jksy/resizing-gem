# frozen_string_literal: true

source 'https://rubygems.org'

# Specify your gem's dependencies in resizing.gemspec
gemspec

# Allow testing against different Rails versions (e.g. RAILS_VERSION=8.0).
# Unset, the newest supported Rails is used.
rails_version = ENV['RAILS_VERSION'] || '8.1'
# "~> 8.0" would allow any 8.x, so a major.minor version is pinned to that
# minor series ("~> 8.0.0").
rails_version = "#{rails_version}.0" if rails_version.count('.') == 1
gem 'rails', "~> #{rails_version}"

# Allow testing against different Faraday versions (e.g. FARADAY_VERSION=1.10).
# Unset, the gemspec constraint picks the latest release.
faraday_version = ENV['FARADAY_VERSION']
gem 'faraday', "~> #{faraday_version}" if faraday_version

# Allow testing against different CarrierWave versions (e.g. CARRIERWAVE_VERSION=2.2).
# Unset, the gemspec constraint picks the latest release.
# Bundler before 4 lets this line replace the gemspec constraint, so its lower
# bound is repeated: CarrierWave 2.2.0 does not load without mimemagic/overlay.
carrierwave_version = ENV['CARRIERWAVE_VERSION']
gem 'carrierwave', "~> #{carrierwave_version}", '>= 2.2.5' if carrierwave_version

gem 'byebug'
gem 'mysql2'
gem 'pry-byebug'
gem 'rake', '~> 13.0'
