# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "postia"
  spec.version = "1.0.0"
  spec.authors = ["Postia"]
  spec.email = ["support@postia.app"]

  spec.summary = "Official Ruby SDK for the Postia API"
  spec.description = "Write, schedule, and publish social media posts using the Postia API."
  spec.homepage = "https://developers.postia.app"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/Postia-SDK/postia-ruby"
  spec.metadata["documentation_uri"] = "https://developers.postia.app/api/"

  spec.files = Dir.chdir(__dir__) do
    Dir["lib/**/*.rb", "README.md", "LICENSE"]
  end
  spec.require_paths = ["lib"]
end
