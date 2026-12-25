# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # The hand-written half of the contract:
    #   base.yml       document information, security schemes and shared schemas
    #   resources/*.yml one file per JSON:API resource controller under api/v1
    #   paths/*.yml    literal operations for endpoints that are not JSON:API resources
    #   gaps.yml       operations not yet documented (may only shrink)
    #   excluded.yml   routes that are deliberately not documented, each with a reason
    class Config
      def initialize(dir = ApiContract.root.join(CONFIG_DIR))
        @dir = Pathname(dir)
      end

      def base
        load_file('base.yml')
      end

      def resources
        @resources ||= yaml_files('resources').to_h { |file| [file.basename('.yml').to_s, read(file)] }
      end

      def paths
        yaml_files('paths').reduce({}) do |all, file|
          all.merge(read(file)) { |path, a, b| a.merge(b) { raise Error, "#{path} is described twice" } }
        end
      end

      def gaps
        Array(load_file('gaps.yml')['operations'])
      end

      def excluded
        load_file('excluded.yml').fetch('operations', {})
      end

      private

      def yaml_files(name)
        Dir[@dir.join(name, '*.yml')].map { |file| Pathname(file) }
      end

      def load_file(name)
        file = @dir.join(name)
        file.exist? ? read(file) : {}
      end

      def read(file)
        YAML.safe_load_file(file, aliases: true) || {}
      end
    end
  end
end
