# frozen_string_literal: true

require 'test_helper'

class GemspecTest < Minitest::Test
  def setup
    # The gemspec lists files with git ls-files, which fails in a worktree whose .git points
    # outside the container.
    skip 'git ls-files is unavailable in this checkout' if files.empty?
  end

  def files
    @files ||= Gem::Specification.load(File.expand_path('../resizing.gemspec', __dir__)).files
  end

  def test_packages_the_library_and_readmes
    assert_includes files, 'lib/resizing.rb'
    assert_includes files, 'README.md'
    assert_includes files, 'README.ja.md'
    assert_includes files, 'LICENSE.txt'
  end

  def test_packages_the_cassettes_mock_client_reads
    assert_includes files, 'test/vcr/client/post.yml'
    assert_includes files, 'test/vcr/client/metadata.yml'
  end

  def test_leaves_out_development_only_files
    development_only = files.select do |file|
      file.start_with?('.github/', '.devcontainer/', 'git-hooks/', 'bin/') ||
        %w[.gitignore .rubocop.yml AGENTS.md CLAUDE.md docker-compose.yml].include?(file)
    end

    assert_empty development_only
  end
end
