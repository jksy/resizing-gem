# frozen_string_literal: true

require_relative 'lib/resizing/version'

Gem::Specification.new do |spec|
  spec.name          = 'resizing'
  spec.version       = Resizing::VERSION
  spec.authors       = ['Junichiro Kasuya']
  spec.email         = ['junichiro.kasuya@gmail.com']

  spec.summary       = 'Client and utilities for Resizing'
  spec.description   = 'Client and utilities for Resizing '
  spec.homepage      = 'https://github.com/jksy/resizing-gem'
  spec.license       = 'MIT'
  spec.required_ruby_version = Gem::Requirement.new('>= 3.1.0')

  spec.metadata['allowed_push_host'] = 'https://rubygems.org'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = 'https://github.com/jksy/resizing-gem.'
  # spec.metadata["changelog_uri"] = "TODO: Put your gem's CHANGELOG.md URL here."

  # test/ stays because MockClient reads its responses from test/vcr/client.
  development_only_dirs = %w[.github/ .devcontainer/ git-hooks/ bin/].freeze
  development_only_files = %w[.gitignore .rubocop.yml AGENTS.md CLAUDE.md docker-compose.yml].freeze
  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    `git ls-files -z`.split("\x0").reject do |file|
      file.start_with?(*development_only_dirs) || development_only_files.include?(file)
    end
  end
  spec.require_paths = ['lib']
  spec.add_runtime_dependency 'faraday', '>= 1.0', '< 3'
  spec.add_runtime_dependency 'faraday-multipart', '>= 1.0'
  spec.add_development_dependency 'carrierwave', '>= 2.2.5', '< 4'
  spec.add_development_dependency 'fog-aws'
  # minitest 6 needs Ruby 3.2+, so Ruby 3.1 keeps resolving to 5.x.
  spec.add_development_dependency 'minitest', '>= 5.16', '< 7'
  spec.add_development_dependency 'minitest-ci'
  # minitest/mock moved out of minitest into this gem in minitest 6.
  spec.add_development_dependency 'minitest-mock'
  spec.add_development_dependency 'mysql2'
  spec.add_development_dependency 'rubocop'
  spec.add_development_dependency 'simplecov'
  spec.add_development_dependency 'simplecov-cobertura'
  spec.add_development_dependency 'timecop'
  spec.add_development_dependency 'vcr'
end
