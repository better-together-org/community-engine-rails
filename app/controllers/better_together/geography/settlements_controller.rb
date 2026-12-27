# frozen_string_literal: true

module BetterTogether
  module Geography
    class SettlementsController < FriendlyResourceController # rubocop:todo Style/Documentation
      before_action :set_geography_settlement, only: %i[show weather edit update destroy]
      before_action :authorize_geography_settlement,
                    only: %i[show weather edit update destroy]
      after_action :verify_authorized, except: :index

      # GET /geography/settlements
      def index
        authorize resource_class
        @geography_settlements = policy_scope(
          resource_collection
        )
      end

      # GET /geography/settlements/1
      # The communities located here, through the viewer's policy scope so visibility never widens.
      def show
        @located_communities = policy_scope(::BetterTogether::Community)
                               .foreground
                               .located_in(@geography_settlement)
                               .with_translations
                               .order(:identifier)
        @weather_location = weather_location_for(@geography_settlement)
      end

      # GET /geography/settlements/1/weather
      # The weather panel, loaded into the settlement page's Weather tab. Reads stored rows only.
      def weather
        @weather_location = weather_location_for(@geography_settlement)
        return render_not_found if @weather_location.nil?

        @weather_panel = ::BetterTogether::Weather::SettlementPanel.new(@weather_location)
      end

      # GET /geography/settlements/new
      def new
        @geography_settlement = resource_class.new
        authorize_geography_settlement
      end

      # GET /geography/settlements/1/edit
      def edit; end

      # POST /geography/settlements
      def create # rubocop:todo Metrics/MethodLength
        @geography_settlement = resource_class.new(geography_settlement_params)
        authorize_geography_settlement

        if @geography_settlement.save
          redirect_to @geography_settlement, notice: t('flash.generic.created', resource: t('resources.settlement'))
        else
          respond_to do |format|
            format.turbo_stream do
              render turbo_stream: turbo_stream.update(
                'form_errors',
                partial: 'layouts/better_together/errors',
                locals: { object: @geography_settlement }
              )
            end
            format.html { render :new, status: :unprocessable_content }
          end
        end
      end

      # PATCH/PUT /geography/settlements/1
      def update # rubocop:todo Metrics/MethodLength
        if @geography_settlement.update(geography_settlement_params)
          redirect_to @geography_settlement, notice: t('flash.generic.updated', resource: t('resources.settlement')),
                                             status: :see_other
        else
          respond_to do |format|
            format.turbo_stream do
              render turbo_stream: turbo_stream.update(
                'form_errors',
                partial: 'layouts/better_together/errors',
                locals: { object: @geography_settlement }
              )
            end
            format.html { render :edit, status: :unprocessable_content }
          end
        end
      end

      # DELETE /geography/settlements/1
      def destroy
        @geography_settlement.destroy
        redirect_to geography_settlements_url, notice: t('flash.generic.destroyed', resource: t('resources.settlement')), # rubocop:disable Layout/LineLength
                                               status: :see_other
      end

      private

      # nil when weather is off or this settlement has no active location, which hides the tab.
      def weather_location_for(settlement)
        return unless ::BetterTogether::Weather.feature_enabled?

        ::BetterTogether::Weather::Location.active.includes(:source, :current_condition)
                                           .find_by(settlement: settlement)
      end

      # Use callbacks to share common setup or constraints between actions.
      def set_geography_settlement
        @geography_settlement = set_resource_instance
      end

      # Adds a policy check for the settlement
      def authorize_geography_settlement
        authorize @geography_settlement
      end

      def resource_class
        ::BetterTogether::Geography::Settlement
      end

      def resource_collection
        resource_class
          .includes(:country, :regions, :state)
          .order(:identifier)
          .with_translations
      end

      # Only allow a list of trusted parameters through.
      def geography_settlement_params
        params.require(:geography_settlement).permit(*resource_class.permitted_attributes)
      end
    end
  end
end
