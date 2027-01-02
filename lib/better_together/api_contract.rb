# frozen_string_literal: true

require 'yaml'
require 'json'
require 'pathname'

module BetterTogether
  # The OpenAPI document, generated from routes and JSON:API resources plus the small YAML files in
  # config/api_contract, and the checks that keep it in step with the code.
  module ApiContract
    class Error < StandardError; end

    CONFIG_DIR = 'config/api_contract'
    DOCUMENT_PATH = 'swagger/v1/swagger.yaml'
    VERBS = %w[get post put patch delete].freeze

    def self.root
      BetterTogether::Engine.root
    end

    # The host application, when it keeps additions of its own in config/api_contract.
    def self.host_root
      app = Rails.root if defined?(Rails.root) && Rails.root
      app if app && app != root && app.join(CONFIG_DIR).directory?
    end

    # Where the generated document lives: a host with additions writes a full document of its own.
    def self.output_root
      host_root || root
    end

    def self.document_path
      output_root.join(DOCUMENT_PATH)
    end

    # "get /api/v1/roles/{id}"
    def self.key(verb, path)
      "#{verb.to_s.downcase} #{path}"
    end
  end
end

require_relative 'api_contract/inventory'
require_relative 'api_contract/config'
require_relative 'api_contract/resource_schema'
require_relative 'api_contract/security'
require_relative 'api_contract/parameter_list'
require_relative 'api_contract/resource_operations'
require_relative 'api_contract/relationship_operations'
require_relative 'api_contract/document'
require_relative 'api_contract/check'
require_relative 'api_contract/document_shapes'
require_relative 'api_contract/breaking_changes'
