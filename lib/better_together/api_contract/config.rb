# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # The hand-written half of the contract:
    #   base.yml       document information, security schemes and shared schemas
    #   resources/*.yml one file per JSON:API resource controller under api/v1
    #   paths/*.yml    literal operations for endpoints that are not JSON:API resources
    #   gaps.yml       operations not yet documented (may only shrink)
    #   excluded.yml   routes that are deliberately not documented, each with a reason
    # A host application's files of the same names are added to the engine's.
    class Config
      def initialize(dirs = [ApiContract.root, ApiContract.host_root].compact.map { |root| root.join(CONFIG_DIR) })
        @dirs = Array(dirs).map { |dir| Pathname(dir) }
      end

      def base
        load_all('base.yml').reduce({}) { |all, data| combine(all, data) }
      end

      def resources
        @resources ||= yaml_files('resources').each_with_object({}) do |file, all|
          name = file.basename('.yml').to_s
          all[name] = combine(all.fetch(name, {}), read(file))
        end
      end

      def paths
        yaml_files('paths').reduce({}) do |all, file|
          all.merge(read(file)) { |path, a, b| a.merge(b) { raise Error, "#{path} is described twice" } }
        end
      end

      def gaps
        load_all('gaps.yml').flat_map { |data| Array(data['operations']) }
      end

      def excluded
        load_all('excluded.yml').reduce({}) { |all, data| all.merge(data['operations'] || {}) }
      end

      private

      # A host adds to the engine's lists (write_only, public and so on) rather than replacing them.
      def combine(ours, theirs)
        ours.deep_merge(theirs) { |_, a, b| a.is_a?(Array) && b.is_a?(Array) ? a | b : b }
      end

      def yaml_files(name)
        @dirs.flat_map { |dir| Dir[dir.join(name, '*.yml')].map { |file| Pathname(file) } }
      end

      def load_all(name)
        @dirs.map { |dir| dir.join(name) }.select(&:exist?).map { |file| read(file) }
      end

      def read(file)
        YAML.safe_load_file(file, aliases: true) || {}
      end
    end
  end
end
