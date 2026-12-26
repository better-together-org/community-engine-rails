# frozen_string_literal: true

module BetterTogether
  class Category < PlatformRecord # rubocop:todo Style/Documentation
    include Attachments::Images
    include Followable
    include Identifier
    include Metrics::Viewable
    include Positioned
    include Privacy
    include Protected
    include Translatable

    # Offered on the form. Any #RRGGBB value is accepted; chips pick a readable text colour for it.
    SWATCHES = {
      blue: '#0072B2', sky: '#56B4E9', green: '#009E73', yellow: '#F0E442',
      orange: '#E69F00', red: '#D55E00', purple: '#CC79A7', grey: '#555555'
    }.freeze

    attachable_cover_image

    has_many :categorizations, dependent: :destroy
    has_many :pages, through: :categorizations, source: :categorizable, source_type: 'BetterTogether::Page'

    translates :name, type: :string
    translates :description, backend: :action_text

    # slug_uniqueness: false — Identifier (included above) already declares a
    # platform-scoped `validates :slug, uniqueness: { scope: :platform_id }`.
    # Leaving this default (true) adds a second, unscoped uniqueness validator
    # on the same column, which rejects legitimate same-slug records on
    # different platforms even though Identifier's own scoping would allow it.
    slugged :name, slug_uniqueness: false

    validates :name, presence: true
    validates :type, presence: true
    validates :color, format: { with: /\A#\h{6}\z/ }, allow_blank: true

    # Cached cards draw the colour, so records in this category are touched when it changes.
    after_update_commit :touch_categorized, if: :saved_change_to_color?

    def self.permitted_attributes(id: false, destroy: false)
      super + %i[
        type icon color
      ]
    end

    # Category#privacy is only consumed by ActiveStorageSecurity's cover_image
    # gate -- it isn't used anywhere to hide/show the category itself. Ceiling
    # validation would otherwise cap it at the current platform's own privacy
    # tier, which breaks CategoryBuilder's seed data: every fresh install's
    # host platform is created with privacy: 'private' (see db/seeds.rb), so
    # a freshly seeded Category (privacy defaults to 'public') would fail
    # `better_together_categories`-`privacy` cannot be more open than the
    # platform on every `db:seed`. Categories are shared structural taxonomy,
    # not privacy-scoped content, so they don't need the ceiling at all.
    def privacy_ceiling_exempt?
      true
    end

    def self.privacy_ceiling_wrapper_columns
      []
    end

    # Distinct categories in use across a relation of categorizable records
    # (e.g. a policy-scoped Posts or Events relation), alphabetically sorted
    # by translated name. Centralizes the "in-use categories" sidebar query
    # so every categorized-resource index shares one join + sort instead of
    # each controller re-deriving it — a locale-fallback-safe or null-safe
    # sort fix made here reaches all callers instead of only one copy.
    #
    # Sorted in Ruby (not a DB-level ORDER BY on the Mobility translation
    # join) deliberately: category counts per index are small, and this
    # avoids a locale-fallback join subtler than the one search_text already
    # does in ContentSearchFilter.
    def self.used_by(relation)
      category_ids = ::BetterTogether::Categorization
                     .where(categorizable_type: relation.klass.name, categorizable_id: relation.select(:id))
                     .select(:category_id)

      where(id: category_ids).with_translations.to_a.sort_by { |category| category.name.to_s.downcase }
    end

    # Readable text colour (white or near-black) for chips drawn in this category's colour.
    def color_text
      ColorContrast.text_color_for(color) if color.present?
    end

    def as_category
      becomes(self.class.base_class)
    end

    configure_attachment_cleanup

    private

    def touch_categorized
      rows = BetterTogether::Categorization.where(category_id: id).pluck(:categorizable_type, :categorizable_id)
      rows.group_by(&:first).each do |type, pairs|
        ActiveRecord::Base.polymorphic_class_for(type).where(id: pairs.map(&:last)).touch_all
      end
    end
  end
end
