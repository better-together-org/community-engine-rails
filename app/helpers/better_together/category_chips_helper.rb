# frozen_string_literal: true

module BetterTogether
  # The coloured chip that names a category wherever one is shown.
  module CategoryChipsHelper
    # A category's name on its colour. Without a colour it is a neutral badge. The border keeps the chip
    # visible in forced-colour modes.
    def category_chip(category, rounded: true, style: 'secondary', link: nil)
      colored = hex_color?(category)
      options = {
        class: ['badge category-chip icon-above-stretched-link', ('rounded-pill' if rounded),
                ("text-bg-#{style}" unless colored), ('text-decoration-none' if link)].compact.join(' '),
        style: category_chip_style(category)
      }
      link ? link_to(category.name, link, options) : content_tag(:span, category.name, options)
    end

    def category_chip_style(category)
      return 'border: 1px solid transparent;' unless hex_color?(category)

      "background-color: #{category.color}; color: #{category.color_text}; border: 1px solid transparent;"
    end

    private

    def hex_color?(category)
      category.color.to_s.match?(/\A#\h{6}\z/)
    end
  end
end
